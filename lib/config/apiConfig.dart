import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

const apiUrl = 'http://192.168.68.117:3000/';

BaseOptions options = BaseOptions(
  baseUrl: apiUrl,
  connectTimeout: Duration(seconds: 60),
  receiveTimeout: Duration(seconds: 60),
  validateStatus: (status) {
    return true;
  },
);

var _freshDio = Dio(options);

Dio httpClient() {
  _freshDio.interceptors.add(PrettyDioLogger(
    requestHeader: !kReleaseMode,
    requestBody: !kReleaseMode,
    responseBody: !kReleaseMode,
  ));
  _freshDio.interceptors.add(HeaderInterceptor());
  return _freshDio;
}

class HeaderInterceptor extends Interceptor {
  // final Dio dio;
  // String? refreshToken;
  // String? accessToken;
  //
  // bool isRefreshing = false;
  // List<Function(String)> requestQueue = [];
  // HeaderInterceptor(this.dio);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler,) async {
    Map<String, String> headers = {};
    headers['Client-Service'] = 'frontend-client';
    headers['Accept'] = 'application/json';
    headers['Content-Type'] = 'application/json';
    options.headers.addAll(headers);
    return super.onRequest(options, handler);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (response.data['status'] == 401) {
      //sessionExpired.value = true;
    } else {
      //sessionExpired.value = false;
    }
    return super.onResponse(response, handler);
  }

  @override
  void onError(DioError err, ErrorInterceptorHandler handler) async {
    // Check if the error is due to an expired token
    // if (err.response?.statusCode == 401 && _isTokenExpiredError(err)) {
    //   // Refresh the token if not already refreshing
    //   if (!isRefreshing) {
    //     isRefreshing = true;
    //
    //     try {
    //       final newAccessToken = await _refreshToken();
    //       accessToken = newAccessToken;
    //
    //       // Retry all the queued requests
    //       for (var completer in requestQueue) {
    //         completer(newAccessToken);
    //       }
    //       requestQueue.clear();
    //       isRefreshing = false;
    //
    //       // Retry the original request with the new token
    //       final retryRequest = await _retry(err.requestOptions);
    //       return handler.resolve(retryRequest);
    //     } catch (e) {
    //       isRefreshing = false;
    //       requestQueue.clear();
    //       return handler.next(err); // Token refresh failed
    //     }
    //   } else {
    //     // Queue up requests while refreshing
    //     final completer = (String newToken) {
    //       return handler.resolve(_retry(err.requestOptions) as Response);
    //     };
    //     requestQueue.add(completer);
    //   }
    // } else {
    //   handler.next(err);
    // }
    return super.onError(err, handler);
  }
// Future<Response> _retry(RequestOptions requestOptions) async {
//   final options = Options(
//     method: requestOptions.method,
//     headers: requestOptions.headers,
//   );
//
//   return dio.request(
//     requestOptions.path,
//     options: options,
//     data: requestOptions.data,
//     queryParameters: requestOptions.queryParameters,
//   );
// }
//
// Future<String> _refreshToken() async {
//   final response = await dio.post('/auth/refresh', data: {
//     'refresh_token': refreshToken,
//   });
//   if (response.statusCode == 200) {
//     return response.data['access_token'];
//   } else {
//     throw Exception('Failed to refresh token');
//   }
// }
//
// bool _isTokenExpiredError(DioError err) {
//   // Customize this based on your API error response
//   return err.response?.data['status'] == 401;
// }
}