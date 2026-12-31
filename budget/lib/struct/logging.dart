import 'dart:async';

// Keeps an error that nothing else handles from ending the app
captureLogs(Function body) {
  runZonedGuarded(
    () async {
      await body();
    },
    (error, stackTrace) {
      print("Uncaught error: $error\n$stackTrace");
    },
  );
}
