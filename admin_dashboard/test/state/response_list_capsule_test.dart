import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:form_concierge_client/form_concierge_client.dart';
import 'package:form_concierge_flutter/src/features/responses/presentation/capsules/response_list_capsule.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'deleting the latest reply keeps the page, answers and remaining history in sync',
    () async {
      final timestamp = DateTime.utc(2026).toIso8601String();
      final ids = [2, 1];
      final deleted = <int>[];
      final client = Client(
        'https://api.example.com',
        httpClient: MockClient((request) async {
          final path = request.url.path;
          if (request.method == 'DELETE') {
            expect(path, startsWith('/api/admin/responses/7/replies/'));
            final id = int.parse(request.url.pathSegments.last);
            if (id != ids.first) {
              return http.Response('{"error":"Changed"}', 409);
            }
            deleted.add(ids.removeAt(0));
            return http.Response('{"ok":true}', 200);
          }
          switch (path) {
            case '/api/admin/surveys/1/responses':
              expect(request.url.queryParameters['offset'], '10');
              return http.Response(
                jsonEncode([
                  {
                    'id': 7,
                    'surveyId': 1,
                    'submittedAt': timestamp,
                    'replyCount': ids.length,
                    'latestReplyId': ids.firstOrNull,
                  },
                ]),
                200,
              );
            case '/api/admin/surveys/1/responses/count':
              return http.Response('{"count":11}', 200);
            case '/api/admin/surveys/1/questions':
              return http.Response('[]', 200);
            case '/api/admin/responses/7/replies':
              return http.Response(
                jsonEncode([
                  for (final id in ids)
                    {
                      'id': id,
                      'surveyResponseId': 7,
                      'anonymousAccountId': 'anon',
                      'body': 'Reply',
                      'createdAt': timestamp,
                    },
                ]),
                200,
              );
            default:
              throw StateError(path);
          }
        }),
      );
      addTearDown(client.close);
      client.auth.token = 'admin';
      var state = const ResponseListState(
        pageSize: 10,
        answersByResponseId: {
          7: [
            Answer(surveyResponseId: 7, questionId: 3, textValue: 'Original'),
          ],
        },
      );
      final manager = ResponseListManager(
        client: client,
        getState: (_) => state,
        setState: (_, next) => state = next,
      );
      await manager.loadResponses(1, page: 1);
      await manager.loadRepliesForResponse(1, 7);
      void checkHistory() {
        expect(state.currentPage, 1);
        expect(state.responses.single.replyCount, ids.length);
        expect(state.responses.single.latestReplyId, ids.firstOrNull);
        expect(state.repliesByResponseId[7]!.map((reply) => reply.id), ids);
        expect(state.answersByResponseId[7]!.single.textValue, 'Original');
      }

      checkHistory();
      ids.insert(0, 3);
      expect(
        await manager.deleteLatestReply(1, 7, 2),
        ReplyDeletionResult.changed,
      );
      expect(deleted, isEmpty);
      checkHistory();
      for (final id in [3, 2, 1]) {
        expect(
          await manager.deleteLatestReply(1, 7, id),
          ReplyDeletionResult.deleted,
        );
        checkHistory();
      }
      expect(deleted, [3, 2, 1]);
    },
  );
}
