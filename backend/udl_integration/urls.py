from django.urls import path

from udl_integration import views

urlpatterns = [
    path("status/", views.status, name="udl-status"),
    path("packages/", views.packages, name="udl-packages"),
    path("packages/<int:revision_id>/download/", views.request_download, name="udl-request-download"),
    path("events/", views.events, name="udl-events"),
]
