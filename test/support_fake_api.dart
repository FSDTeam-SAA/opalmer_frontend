import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';

typedef Answer = dynamic Function(String path, dynamic data);

/// Records every request and answers it with [answer]. A thrown int becomes
/// that HTTP status.
class FakeApi implements ApiClient {
  FakeApi(this.answer);
  Answer answer;
  final List<({String method, String path, dynamic data})> calls = [];

  Iterable<dynamic> sent(String method, String path) => calls
      .where((call) => call.method == method && call.path == path)
      .map((call) => call.data);

  Future<Response> _reply(String method, String path, dynamic data) async {
    calls.add((method: method, path: path, data: data));
    final options = RequestOptions(path: path);
    try {
      return Response(
        requestOptions: options,
        statusCode: 200,
        data: answer(path, data),
      );
    } on int catch (status) {
      throw DioException(
        requestOptions: options,
        response: Response(requestOptions: options, statusCode: status),
      );
    }
  }

  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) =>
      _reply('GET', path, queryParameters);
  @override
  Future<Response> post(String path, {dynamic data, Options? options}) =>
      _reply('POST', path, data);
  @override
  Future<Response> put(String path, {dynamic data}) =>
      _reply('PUT', path, data);
  @override
  Future<Response> patch(String path, {dynamic data}) =>
      _reply('PATCH', path, data);
  @override
  Future<Response> delete(String path) => _reply('DELETE', path, null);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

UserModel testUser(String type) => UserModel(
  id: '$type-1',
  username: 'Test $type',
  role: 'user',
  type: type,
  schoolId: 'school-1',
);

Widget testApp(
  FakeApi api,
  Widget home, {
  String type = 'student',
  List<Override> overrides = const [],
}) => ProviderScope(
  overrides: [
    apiClientProvider.overrideWithValue(api),
    authStateProvider.overrideWith((ref) => testUser(type)),
    ...overrides,
  ],
  child: MaterialApp(home: home),
);

const testLanguages = {
  'data': {
    'available': true,
    'languages': [
      {'code': 'en', 'name': 'English', 'quality': 'full'},
      {'code': 'es', 'name': 'Spanish', 'quality': 'full'},
      {'code': 'fr', 'name': 'French', 'quality': 'full'},
      {'code': 'af', 'name': 'Afrikaans', 'quality': 'full'},
    ],
    'names': {'bn': 'Bengali (Bangla)'},
  },
};
