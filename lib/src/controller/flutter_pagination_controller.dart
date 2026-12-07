import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:pagination_controller/pagination_controller.dart';

class FlutterPaginationController<
  ItemType,
  PM extends PaginationMethod,
  ErrorType
>
    with ChangeNotifier, PaginationHandler<ItemType, PM, ErrorType>
    implements PaginationController<ItemType, PM, ErrorType> {
  PaginationControllerState<ItemType, PM, ErrorType> _state;

  @override
  final PM firstPagePointer;

  @override
  Future<PaginationResult<ItemType, PM, ErrorType>> Function(PM pagination)
  getPageFunc;

  FlutterPaginationController({
    required this.firstPagePointer,
    ScrollController? scrollController,
    bool loadFirstPageOnInit = true,
    PaginationControllerState<ItemType, PM, ErrorType>? initialState,
    required this.getPageFunc,
    this._mapException,
  }) : scrollController = scrollController ?? ScrollController(),
       _shouldDisposeScrollController = scrollController == null,
       _state =
           initialState ??
           DataListPCState(
             itemList: [],
             lastPagination: firstPagePointer,
             isLastItems: false,
           ) {
    this.scrollController.addListener(_handleScroll);

    if (loadFirstPageOnInit) unawaited(getFirst());
  }

  @override
  final ScrollController scrollController;

  @override
  ValueListenable<bool> get isProcessing => _isProcessing;

  @override
  PaginationControllerState<ItemType, PM, ErrorType> get state => _state;

  final ErrorType? Function(Object error, StackTrace stackTrace)? _mapException;

  final bool _shouldDisposeScrollController;

  final double _nextPageTriggerExtent = 200;

  int _currentOperationId = 0;

  final ValueNotifier<bool> _isProcessing = ValueNotifier(false);

  bool _isDisposed = false;

  void _handleScroll() {
    if (_state is! DataListPCState<ItemType, PM, ErrorType>) return;
    if (!_isNearListEnd()) return;

    unawaited(getNext());
  }

  bool _isNearListEnd() {
    final position = scrollController.position;

    return position.extentAfter < _nextPageTriggerExtent &&
        position.userScrollDirection == ScrollDirection.reverse;
  }

  @override
  Future<void> getFirst() =>
      _loadPage(firstPagePointer, shouldReplaceOldList: true);

  @override
  Future<void> getNext() async {
    if (_isProcessing.value || _hasReachedLastPage()) return;

    await _loadPage(_state.nextPagination ?? firstPagePointer);
  }

  @override
  Future<void> refreshCurrent() => _loadPage(
    _state.refreshingPagination ?? firstPagePointer,
    shouldReplaceOldList: true,
    keptPagination: _state.lastPagination,
  );

  @override
  void updateItemAt(int index, ItemType newItem) {
    _state = _state.updateItemAt(index, newItem);
    notifyListeners();
  }

  @override
  void removeItemAt(int index) {
    _state = _state.removeItemAt(index);
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    scrollController.removeListener(_handleScroll);
    if (_shouldDisposeScrollController) scrollController.dispose();
    _isProcessing.dispose();
    super.dispose();
  }

  bool _hasReachedLastPage() => switch (_state) {
    DataListPCState<ItemType, PM, ErrorType>(:final isLastItems) => isLastItems,
    EmptyListPCState<ItemType, PM, ErrorType>() ||
    ErrorListPCState<ItemType, PM, ErrorType>() => false,
  };

  // A new operation supersedes the running one: responses of older
  // operations are dropped, so the latest request always wins.
  Future<void> _loadPage(
    PM pagination, {
    bool shouldReplaceOldList = false,
    PM? keptPagination,
  }) async {
    if (_isDisposed) return;

    final operationId = _startOperation();
    try {
      final nextState = await _fetchState(pagination, shouldReplaceOldList);
      if (!_isCurrentOperation(operationId)) return;

      _state = keptPagination == null
          ? nextState
          : nextState.copyWithPagination(keptPagination);
      notifyListeners();
    } finally {
      if (_isCurrentOperation(operationId)) _isProcessing.value = false;
    }
  }

  int _startOperation() {
    _currentOperationId += 1;
    _isProcessing.value = true;

    return _currentOperationId;
  }

  bool _isCurrentOperation(int operationId) =>
      operationId == _currentOperationId && !_isDisposed;

  Future<PaginationControllerState<ItemType, PM, ErrorType>> _fetchState(
    PM pagination,
    bool shouldReplaceOldList,
  ) async {
    try {
      return await handlePagination(pagination, shouldReplaceOldList);
    } catch (error, stackTrace) {
      return ErrorListPCState(
        lastPagination: pagination,
        description: _describeException(error, stackTrace),
      );
    }
  }

  ErrorType? _describeException(Object error, StackTrace stackTrace) {
    final mapException = _mapException;
    if (mapException != null) return mapException(error, stackTrace);

    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'pagination_controller',
        context: ErrorDescription('while loading a page'),
      ),
    );
    return null;
  }
}
