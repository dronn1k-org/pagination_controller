import 'package:flutter/foundation.dart';
import 'package:pagination_controller/src/base/pagination_controller.dart';
import 'package:pagination_controller/src/base/pagination_controller_result.dart';
import 'package:pagination_controller/src/base/pagination_controller_state.dart';
import 'package:pagination_controller/src/base/pagination_method.dart';

mixin PaginationHandler<ItemType, PM extends PaginationMethod, ErrorType>
    implements PaginationController<ItemType, PM, ErrorType> {
  @protected
  Future<PaginationControllerState<ItemType, PM, ErrorType>> handlePagination(
    PM pagination, [
    bool replaceOldList = false,
  ]) async {
    final pageResult = await getPageFunc(pagination);

    // The state is read only after the response, so changes made while the
    // page was loading are merged instead of being overwritten.
    return switch (pageResult) {
      SuccessPaginationResult<ItemType, PM, ErrorType>() => _mergeSuccessPage(
        pageResult,
        replaceOldList,
      ),
      ErrorPaginationResult<ItemType, PM, ErrorType>(
        :final pagination,
        :final data,
      ) =>
        ErrorListPCState(lastPagination: pagination, description: data),
    };
  }

  PaginationControllerState<ItemType, PM, ErrorType> _mergeSuccessPage(
    SuccessPaginationResult<ItemType, PM, ErrorType> pageResult,
    bool shouldReplaceOldList,
  ) {
    final currentItemList = switch (state) {
      DataListPCState<ItemType, PM, ErrorType>(:final itemList) => itemList,
      EmptyListPCState<ItemType, PM, ErrorType>() ||
      ErrorListPCState<ItemType, PM, ErrorType>() => <ItemType>[],
    };
    final newItemList = pageResult.itemList;
    final pagination = pageResult.pagination;

    if (newItemList.isEmpty) {
      return pagination == firstPagePointer
          ? EmptyListPCState(lastPagination: pagination)
          : DataListPCState(
              itemList: currentItemList,
              lastPagination: pagination,
              isLastItems: true,
            );
    }

    return DataListPCState(
      itemList: shouldReplaceOldList
          ? newItemList
          : [...currentItemList, ...newItemList],
      lastPagination: pagination,
      isLastItems: pageResult.isLastItemList,
    );
  }
}
