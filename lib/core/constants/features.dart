/// Feature switches.
///
/// File uploads (pet photos + report files) need Firebase Storage, which
/// requires the project to be on the Blaze plan. Kept off until Storage is
/// provisioned. Turn on either by flipping the default here or by building with
/// `--dart-define=UPLOADS_ENABLED=true`, then rebuild.
const bool kUploadsEnabled =
    bool.fromEnvironment('UPLOADS_ENABLED', defaultValue: false);

/// User-facing message shown when an upload is attempted while disabled.
const String kUploadsDisabledMessage =
    'File upload isn’t available yet.';
