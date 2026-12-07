## 1.0.0-beta.1

* **BREAKING:** `CubitPaginationController` and `CubitPaginatedListBuilder` were removed. Use `FlutterPaginationController` and `FlutterPaginatedListBuilder` instead.
* **BREAKING:** the package no longer depends on `bloc` and `flutter_bloc`.
* **BREAKING:** minimum supported versions are now Dart 3.14 and Flutter 3.50.
* **BREAKING:** the protected `process` and `disposeDepthProcessor` methods were removed from `FlutterPaginationController`.
* **BREAKING:** `isProcessing` in `PaginationController` and `FlutterPaginationController` is now `ValueListenable<bool>` instead of `ValueNotifier<bool>`, so its value can no longer be set from outside.
* Fixed: a stale `getNext` response no longer overwrites the result of a later `getFirst` or `refreshCurrent`. The latest request always wins.
* Fixed: `updateItemAt` and `removeItemAt` calls made while a page is loading are no longer lost when the page arrives.
* Fixed: an exception thrown by `getPageFunc` no longer disables loading by scroll for good. It now turns into `ErrorListPCState`.
* Fixed: `dispose` removes the scroll listener, disposes the internally created `ScrollController` and `isProcessing`, and responses that arrive after `dispose` are ignored.
* Fixed: `getNext` does nothing while a page is loading or after the last page was loaded.
* Fixed: `ErrorPaginationResult.data` is now passed to `ErrorListPCState.description`.
* Added: optional `mapException` constructor parameter of `FlutterPaginationController`. It converts an exception thrown by `getPageFunc` into `ErrorListPCState.description`. Without it the description is `null` and the exception is reported to `FlutterError.reportError`.
* Changed: `updateItemAt` and `removeItemAt` are now synchronous and throw index errors directly to the caller. They no longer toggle `isProcessing`.
* Changed: `isProcessing` reflects only the current request and does not wait for superseded ones.
* `flutter_lints` was bumped to 6.0.0.
* Tests were migrated to `FlutterPaginationController`.

## 0.1.1

* Version of dependencies was bumped.

## 0.1.0

* updateItemAt method was implemented.
* removeItemAt method was implemented.
* another improvements.

## 0.0.1

* First release
