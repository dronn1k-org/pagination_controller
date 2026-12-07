import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pagination_controller/pagination_controller.dart';

class TemplateData {
  final int index;

  const TemplateData(this.index);
}

List<TemplateData> _testDataList = List<TemplateData>.generate(
  30,
  (index) => TemplateData(index),
);

typedef TestController =
    FlutterPaginationController<TemplateData, OffsetPagination, String>;

typedef TestPageResult =
    PaginationResult<TemplateData, OffsetPagination, String>;

typedef TestDataState = DataListPCState<TemplateData, OffsetPagination, String>;

typedef TestErrorState =
    ErrorListPCState<TemplateData, OffsetPagination, String>;

class PageRequest(final OffsetPagination pagination) {
  final completer = Completer<TestPageResult>();

  void completeWithItems([int? itemCount]) => completer.complete(
    SuccessPaginationResult(
      itemList: List.generate(
        itemCount ?? pagination.limit,
        (index) => TemplateData(pagination.offset + index),
      ),
      pagination: pagination,
    ),
  );

  void completeWithError(Object error) => completer.completeError(error);
}

class ControlledPageSource {
  final List<PageRequest> requestList = [];

  Future<TestPageResult> loadPage(OffsetPagination pagination) {
    final request = PageRequest(pagination);
    requestList.add(request);

    return request.completer.future;
  }
}

class CountingScrollController extends ScrollController {
  int addedListenerCount = 0;
  int removedListenerCount = 0;
  bool isDisposed = false;

  @override
  void addListener(VoidCallback listener) {
    addedListenerCount += 1;
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    removedListenerCount += 1;
    super.removeListener(listener);
  }

  @override
  void dispose() {
    isDisposed = true;
    super.dispose();
  }
}

const _firstPagePointer = OffsetPagination(offset: 0);

TestController _createController(
  ControlledPageSource source, {
  ScrollController? scrollController,
  String? Function(Object error, StackTrace stackTrace)? mapException,
}) => TestController(
  firstPagePointer: _firstPagePointer,
  loadFirstPageOnInit: false,
  scrollController: scrollController,
  getPageFunc: source.loadPage,
  mapException: mapException,
);

Future<void> _loadFirstPage(
  TestController controller,
  ControlledPageSource source,
) async {
  final firstLoading = controller.getFirst();
  source.requestList.last.completeWithItems();
  await firstLoading;
}

Matcher _isDataState({required int itemCount, required int lastOffset}) =>
    isA<TestDataState>()
        .having((state) => state.itemList.length, 'itemList.length', itemCount)
        .having(
          (state) => state.lastPagination.offset,
          'lastOffset',
          lastOffset,
        );

void main() {
  group('pagination tests', () {
    late FlutterPaginationController<TemplateData, OffsetPagination, String>
    controller;
    const firstPagePointer = OffsetPagination(offset: 0);

    setUp(() {
      controller = FlutterPaginationController(
        firstPagePointer: firstPagePointer,
        loadFirstPageOnInit: false,
        getPageFunc: (pagination) async {
          return SuccessPaginationResult(
            itemList: _testDataList
                .skip(pagination.offset)
                .take(pagination.limit)
                .toList(),
            pagination: pagination,
          );
        },
      );
    });

    tearDown(() => controller.dispose());

    test('getFirstPage', () async {
      await controller.getFirst();

      expect(
        controller.state,
        isA<DataListPCState<TemplateData, OffsetPagination, String>>()
            .having((s) => s.isLastItems, 'isLastPage', false)
            .having(
              (s) => s.itemList.length,
              'itemList.length',
              firstPagePointer.limit,
            ),
      );
    });

    test('getSecondPage', () async {
      await controller.getFirst();
      await controller.getNext();

      expect(
        controller.state,
        isA<DataListPCState<TemplateData, OffsetPagination, String>>()
            .having((s) => s.isLastItems, 'isLastPage', false)
            .having(
              (s) => s.itemList.length,
              'itemList.length',
              firstPagePointer.limit * 2,
            )
            .having(
              (s) => s.lastPagination.offset,
              'lastPagination.offset',
              firstPagePointer.limit,
            ),
      );
    });
  });

  group('concurrent loading', () {
    late ControlledPageSource source;
    late TestController controller;

    setUp(() async {
      source = ControlledPageSource();
      controller = _createController(source);
      await _loadFirstPage(controller, source);
    });

    tearDown(() => controller.dispose());

    test('stale getNext response arriving first is dropped', () async {
      final nextLoading = controller.getNext();
      final firstLoading = controller.getFirst();

      source.requestList[1].completeWithItems();
      await nextLoading;

      expect(controller.state, _isDataState(itemCount: 10, lastOffset: 0));
      expect(controller.isProcessing.value, isTrue);

      source.requestList[2].completeWithItems();
      await firstLoading;

      expect(controller.state, _isDataState(itemCount: 10, lastOffset: 0));
      expect(controller.isProcessing.value, isFalse);
    });

    test('stale getNext response arriving last is dropped', () async {
      final nextLoading = controller.getNext();
      final firstLoading = controller.getFirst();

      source.requestList[2].completeWithItems();
      await firstLoading;
      source.requestList[1].completeWithItems();
      await nextLoading;

      expect(controller.state, _isDataState(itemCount: 10, lastOffset: 0));
      expect(controller.isProcessing.value, isFalse);
    });

    test('getNext during loading sends no request', () async {
      final nextLoading = controller.getNext();
      await controller.getNext();

      expect(source.requestList, hasLength(2));

      source.requestList[1].completeWithItems();
      await nextLoading;

      expect(controller.state, _isDataState(itemCount: 20, lastOffset: 10));
    });

    test('local edits during getNext are kept', () async {
      final nextLoading = controller.getNext();
      controller.removeItemAt(0);
      controller.updateItemAt(0, const TemplateData(100));

      source.requestList[1].completeWithItems();
      await nextLoading;

      expect(controller.state, _isDataState(itemCount: 19, lastOffset: 10));
      final itemList = (controller.state as TestDataState).itemList;
      expect(itemList.first.index, 100);
      expect(itemList[1].index, 2);
    });

    test('getNext after the last page sends no request', () async {
      final nextLoading = controller.getNext();
      source.requestList[1].completeWithItems(5);
      await nextLoading;

      await controller.getNext();

      expect(source.requestList, hasLength(2));
      expect(controller.isProcessing.value, isFalse);
    });
  });

  group('exception handling', () {
    test('mapped exception becomes an error state', () async {
      final source = ControlledPageSource();
      final controller = _createController(
        source,
        mapException: (error, stackTrace) => 'mapped: $error',
      );
      addTearDown(controller.dispose);
      await _loadFirstPage(controller, source);

      final nextLoading = controller.getNext();
      source.requestList[1].completeWithError(Exception('boom'));
      await nextLoading;

      expect(
        controller.state,
        isA<TestErrorState>().having(
          (state) => state.description,
          'description',
          'mapped: Exception: boom',
        ),
      );
      expect(controller.isProcessing.value, isFalse);

      unawaited(controller.getNext());

      expect(source.requestList, hasLength(3));
    });

    test('unmapped exception is reported to FlutterError', () async {
      final reportedErrorList = <FlutterErrorDetails>[];
      final originalOnError = FlutterError.onError;
      FlutterError.onError = reportedErrorList.add;
      addTearDown(() => FlutterError.onError = originalOnError);

      final source = ControlledPageSource();
      final controller = _createController(source);
      addTearDown(controller.dispose);

      final firstLoading = controller.getFirst();
      source.requestList.single.completeWithError(Exception('boom'));
      await firstLoading;

      expect(
        controller.state,
        isA<TestErrorState>().having(
          (state) => state.description,
          'description',
          null,
        ),
      );
      expect(reportedErrorList, hasLength(1));
      expect(reportedErrorList.single.exception, isA<Exception>());
    });

    test('exception in getFirst from the constructor', () async {
      final controller = TestController(
        firstPagePointer: _firstPagePointer,
        getPageFunc: (pagination) => throw StateError('boom'),
        mapException: (error, stackTrace) => 'mapped',
      );
      addTearDown(controller.dispose);

      await pumpEventQueue();

      expect(
        controller.state,
        isA<TestErrorState>().having(
          (state) => state.description,
          'description',
          'mapped',
        ),
      );
      expect(controller.isProcessing.value, isFalse);
    });
  });

  group('dispose', () {
    test('response after dispose is ignored', () async {
      final source = ControlledPageSource();
      final controller = _createController(source);

      final firstLoading = controller.getFirst();
      controller.dispose();
      source.requestList.single.completeWithItems();

      await expectLater(firstLoading, completes);
      expect(controller.state, _isDataState(itemCount: 0, lastOffset: 0));
    });

    test('loading after dispose sends no request', () async {
      final source = ControlledPageSource();
      final controller = _createController(source);
      controller.dispose();

      await controller.getFirst();
      await controller.getNext();
      await controller.refreshCurrent();

      expect(source.requestList, isEmpty);
    });

    test('own ScrollController is disposed', () {
      final controller = _createController(ControlledPageSource());
      final scrollController = controller.scrollController;

      controller.dispose();

      expect(() => scrollController.addListener(() {}), throwsA(isA<Error>()));
    });

    test('external ScrollController is kept and unsubscribed', () {
      final scrollController = CountingScrollController();
      addTearDown(scrollController.dispose);
      final controller = _createController(
        ControlledPageSource(),
        scrollController: scrollController,
      );

      controller.dispose();

      expect(scrollController.isDisposed, isFalse);
      expect(scrollController.addedListenerCount, 1);
      expect(scrollController.removedListenerCount, 1);
    });
  });
}
