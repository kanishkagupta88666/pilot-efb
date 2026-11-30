"""Settings for the signed-in browser tests (frontend/e2e-auth).

Like settings_e2e (throwaway database, fixed day), but with sign-in required,
as in a normal install, and with annotation sync and device audit on. The
accounts file is a throwaway one made by scripts/e2e-auth-backend.sh.
"""

import os

from .settings_e2e import *  # noqa: F401,F403

EFB_READING_REQUIRES_SIGN_IN = True
EFB_ANNOTATION_SYNC_ENABLED = True
EFB_DEVICE_AUDIT_ENABLED = True
EFB_ACCOUNTS_FILE = os.environ["EFB_ACCOUNTS_FILE"]
