"""Pilot-app endpoints for the admin portal integration.

These report delivery state and let a signed-in pilot ask for a ``user``
package. They never return the consumer token or the portal's base URL, and
they serve no manual content: installed revisions are read through the
existing ``/api/documents/...`` endpoints.
"""

from django.conf import settings
from rest_framework.decorators import api_view, authentication_classes, permission_classes
from rest_framework.permissions import BasePermission
from rest_framework.response import Response

from documents import access
from documents.models import DocumentVersion
from documents.api_errors import AUTHENTICATION_REQUIRED, FEATURE_DISABLED, ApiError
from documents.permissions import AUTHENTICATION
from udl_integration import sync
from udl_integration.client import UdlError
from udl_integration.models import PublishEvent, ReleasedPackage


class SignedInIntegrationAccess(BasePermission):
    def has_permission(self, request, view) -> bool:
        if not settings.UDL_INTEGRATION_ENABLED:
            raise ApiError(403, FEATURE_DISABLED, "The admin portal integration is not enabled on this server.")
        if not request.user or not request.user.is_authenticated:
            raise ApiError(401, AUTHENTICATION_REQUIRED, "Sign in with a valid token to use this endpoint.")
        return True


def _visible_doc(request):
    """A test for doc IDs this caller may see, by documents/access.py.

    Management and administrators see every package and event. A pilot sees
    those for documents in the pilot's fleet (or for all fleets), judged by
    the installed revisions and by the applicability the portal's documents
    list gave for the package. A package with neither stays hidden from
    pilots.
    """
    reader = access.reader_for(request)
    if reader.all_fleets:
        return lambda doc_id: True
    seen: dict[str, bool] = {}

    def visible(doc_id: str) -> bool:
        if doc_id not in seen:
            installed = DocumentVersion.objects.filter(document_id=doc_id).only("metadata")
            values = [access.version_applicability(version) for version in installed]
            values += ReleasedPackage.objects.filter(doc_id=doc_id).exclude(applicability="").values_list(
                "applicability", flat=True
            )
            seen[doc_id] = any(access.can_read_applicability(reader, value) for value in values)
        return seen[doc_id]

    return visible


def _package(record: ReleasedPackage) -> dict:
    return {
        "revisionId": record.revision_id,
        "docId": record.doc_id,
        "revision": record.revision_number,
        "title": record.title,
        "label": record.label,
        "effectiveDate": record.effective_date.isoformat() if record.effective_date else None,
        "download": record.download,
        "status": record.status,
        "source": record.source,
        "requestedAt": record.user_requested_at.isoformat() if record.user_requested_at else None,
        "installedAt": record.installed_at.isoformat() if record.installed_at else None,
        "deliveredAt": record.portal_delivered_at.isoformat() if record.portal_delivered_at else None,
        "acknowledged": record.acknowledged_at is not None,
        "error": record.last_error or None,
    }


def _event(event: PublishEvent) -> dict:
    return {
        "id": event.event_id,
        "type": event.type,
        "at": event.at.isoformat(),
        "docId": event.doc_id,
        "revision": event.revision_number,
        "revisionId": event.revision_id,
        "label": event.label,
        "effectiveDate": event.effective_date.isoformat() if event.effective_date else None,
        "download": event.download,
        "receivedAt": event.received_at.isoformat(),
    }


@api_view(["GET"])
@authentication_classes(AUTHENTICATION)
@permission_classes([SignedInIntegrationAccess])
def status(request):
    counts = {value: ReleasedPackage.objects.filter(status=value).count() for value in ReleasedPackage.Status.values}
    return Response({
        "enabled": settings.UDL_INTEGRATION_ENABLED,
        "configured": bool(settings.UDL_BASE_URL and settings.UDL_EFB_TOKEN),
        "pollIntervalSeconds": max(30, settings.UDL_POLL_INTERVAL),
        "lastEventsPoll": (sync.SyncCursor.objects.filter(name=sync.EVENTS_CURSOR).values_list("updated_at", flat=True).first()),
        "packages": counts,
        "acknowledgmentsPending": ReleasedPackage.objects.filter(status="installed", acknowledged_at=None).exclude(revision_id=None).count(),
    })


@api_view(["GET"])
@authentication_classes(AUTHENTICATION)
@permission_classes([SignedInIntegrationAccess])
def packages(request):
    visible = _visible_doc(request)
    return Response({"packages": [_package(r) for r in ReleasedPackage.objects.all() if visible(r.doc_id)]})


@api_view(["GET"])
@authentication_classes(AUTHENTICATION)
@permission_classes([SignedInIntegrationAccess])
def events(request):
    """Stored publish events, newest first; ``?after=<id>`` for the ones after a local id."""
    queryset = PublishEvent.objects.order_by("-at", "-id")
    after = request.query_params.get("after")
    if after:
        if not after.isdigit():
            raise ApiError(400, "invalid_parameter", "after must be a whole number.")
        queryset = queryset.filter(id__gt=int(after))
    visible = _visible_doc(request)
    return Response({
        "events": [{"localId": event.id, **_event(event)} for event in queryset[:200] if visible(event.doc_id)]
    })


@api_view(["POST"])
@authentication_classes(AUTHENTICATION)
@permission_classes([SignedInIntegrationAccess])
def request_download(request, revision_id: int):
    record = ReleasedPackage.objects.filter(revision_id=revision_id).only("doc_id").first()
    if record is not None and not _visible_doc(request)(record.doc_id):
        raise ApiError(404, "not_found", f"No released package with revision id {revision_id}.")
    try:
        record, report = sync.request_download(revision_id)
    except ReleasedPackage.DoesNotExist as error:
        raise ApiError(404, "not_found", str(error)) from None
    except UdlError as error:
        raise ApiError(503, "portal_unavailable", "The admin portal could not be reached; try again later.") from error
    code = 200 if record.status == ReleasedPackage.Status.INSTALLED else 502
    return Response({"package": _package(record), "errors": report.errors}, status=code)
