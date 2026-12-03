# hism_management_system

A new Flutter project.

## Direct chat image cleanup

Apply the direct-conversation uniqueness migration with `supabase db push`.
Deploy `cleanup_expired_chat_images` with
`supabase functions deploy cleanup_expired_chat_images --no-verify-jwt`.
The function independently requires the `SUPABASE_SERVICE_ROLE_KEY` as its
Bearer token, so schedule a trusted server-side POST to the function at least
daily with that key in the `Authorization` header. Never put the service-role
key in the Flutter app. Each run removes storage objects for direct messages
older than 10 days, then clears their `image_url` and `image_path`.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
