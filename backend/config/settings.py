import os
from pathlib import Path
import os


BASE_DIR = Path(__file__).resolve().parent.parent

SECRET_KEY = "django-insecure-local-development-only"
DEBUG = True
ALLOWED_HOSTS = ["127.0.0.1", "localhost", "testserver"]

INSTALLED_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "rest_framework",
    "rest_framework.authtoken",
    "documents",
    "udl_integration",
]

MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "documents.api_errors.ApiNotFoundMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]

ROOT_URLCONF = "config.urls"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [],
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
            ],
        },
    },
]

WSGI_APPLICATION = "config.wsgi.application"
ASGI_APPLICATION = "config.asgi.application"

DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.sqlite3",
        "NAME": BASE_DIR / "db.sqlite3",
    }
}

AUTH_PASSWORD_VALIDATORS = [
    {
        "NAME": "django.contrib.auth.password_validation.UserAttributeSimilarityValidator",
    },
    {
        "NAME": "django.contrib.auth.password_validation.MinimumLengthValidator",
    },
    {
        "NAME": "django.contrib.auth.password_validation.CommonPasswordValidator",
    },
    {
        "NAME": "django.contrib.auth.password_validation.NumericPasswordValidator",
    },
]

LANGUAGE_CODE = "en-us"
TIME_ZONE = "UTC"
USE_I18N = True
USE_TZ = True

STATIC_URL = "static/"
DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

#EFB Authentication Settings
EFB_SESSION_DAYS = int(os.environ.get("EFB_SESSION_DAYS", "30"))

REST_FRAMEWORK = {
    "DEFAULT_RENDERER_CLASSES": ["rest_framework.renderers.JSONRenderer"],
    "DEFAULT_PARSER_CLASSES": ["rest_framework.parsers.JSONParser"],
    "DEFAULT_AUTHENTICATION_CLASSES": [],
    # Reading is open (synthetic data). Endpoints that write set their own
    # authentication and permission classes; see documents/permissions.py.
    "DEFAULT_PERMISSION_CLASSES": ["rest_framework.permissions.AllowAny"],
    "EXCEPTION_HANDLER": "documents.api_errors.api_exception_handler",
}

# Endpoints that write data are off unless switched on, and then need a token
# (see documents/permissions.py). Set to "1" to enable.
def _flag(name: str) -> bool:
    return os.environ.get(name, "").strip().lower() in {"1", "true", "yes", "on"}


EFB_AUTHORING_ENABLED = _flag("EFB_AUTHORING_ENABLED")
EFB_ANNOTATION_SYNC_ENABLED = _flag("EFB_ANNOTATION_SYNC_ENABLED")
EFB_DEVICE_AUDIT_ENABLED = _flag("EFB_DEVICE_AUDIT_ENABLED")


# Admin portal (Team A) integration: see docs/team-a-integration.md.
# The consumer token is a server-side secret: never commit it, never send it
# to the browser, never log it.
UDL_INTEGRATION_ENABLED = _flag("UDL_INTEGRATION_ENABLED")
UDL_BASE_URL = os.environ.get("UDL_BASE_URL", "").strip().rstrip("/")
UDL_EFB_TOKEN = os.environ.get("UDL_EFB_TOKEN", "").strip()
UDL_REQUEST_TIMEOUT = float(os.environ.get("UDL_REQUEST_TIMEOUT", "30"))
UDL_DOWNLOAD_TIMEOUT = float(os.environ.get("UDL_DOWNLOAD_TIMEOUT", "300"))
UDL_POLL_INTERVAL = int(os.environ.get("UDL_POLL_INTERVAL", "45"))
UDL_MAX_RETRIES = int(os.environ.get("UDL_MAX_RETRIES", "3"))
UDL_MAX_PACKAGE_BYTES = int(os.environ.get("UDL_MAX_PACKAGE_BYTES", str(64 * 1024 * 1024)))
UDL_MAX_UNCOMPRESSED_BYTES = int(os.environ.get("UDL_MAX_UNCOMPRESSED_BYTES", str(256 * 1024 * 1024)))
UDL_MAX_INSTALL_ATTEMPTS = int(os.environ.get("UDL_MAX_INSTALL_ATTEMPTS", "5"))
# Installed package files. Must be inside the project folder (the PDF reader
# only serves files from known folders under it).
UDL_STORE_DIR = os.environ.get("UDL_STORE_DIR", str(BASE_DIR / "udl_store"))
# Effective dates change at midnight in this zone (integration spec 5.2, 6).
EFB_REVISION_TIME_ZONE = os.environ.get("EFB_REVISION_TIME_ZONE", "America/Chicago")
