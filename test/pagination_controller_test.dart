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
}
