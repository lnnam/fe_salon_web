# salonapp

A new Flutter project.

## Local backend

Start the backend on port 8081, then run the web app with:

```sh
flutter run -d chrome --web-port 8080 --dart-define=API_URL=http://localhost:8081
```

Without `API_URL`, the app uses the production API. The backend's database
configuration is separate; verify which database it uses before changing data.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
