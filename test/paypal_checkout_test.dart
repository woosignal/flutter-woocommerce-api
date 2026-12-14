import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:woosignal/woosignal.dart';

/// Answers requests with a canned status and body, without the network.
class _Reply extends Interceptor {
  final List<RequestOptions> requests = [];
  int statusCode = 200;
  dynamic data;
  bool offline = false;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    requests.add(options);
    if (offline) {
      handler.reject(DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: "offline"));
      return;
    }
    Response response =
        Response(requestOptions: options, statusCode: statusCode, data: data);
    if (statusCode >= 400) {
      handler.reject(DioException(
          requestOptions: options,
          response: response,
          type: DioExceptionType.badResponse));
      return;
    }
    handler.resolve(response);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Reply reply;

  setUp(() async {
    await WooSignal.instance.init(appKey: "app_key");
    reply = _Reply();
    WooSignal.instance.apiProvider.dio.interceptors.add(reply);
  });

  Map<String, dynamic> sentData(RequestOptions request) =>
      jsonDecode((request.data as Map)["data"] as String);

  group('payPalCreatePayment', () {
    test('sends the transactions to WooSignal, never PayPal', () async {
      reply.data = {
        "status": "200",
        "result": {
          "payment_id": "PAYID-1",
          "approval_url": "https://www.paypal.com/checkoutnow?token=EC-1",
          "return_url": "https://api.woosignal.com/v3/paypal/return",
          "cancel_url": "https://api.woosignal.com/v3/paypal/cancel",
        }
      };

      PayPalCheckoutResponse response =
          await WooSignal.instance.payPalCreatePayment(transactions: [
        {
          "amount": {"total": "25.00", "currency": "GBP"}
        }
      ], noteToPayer: "Thanks");

      expect(response.isSuccessful, isTrue);
      expect(response.paymentId, "PAYID-1");
      expect(response.approvalUrl,
          "https://www.paypal.com/checkoutnow?token=EC-1");
      expect(response.returnUrl, "https://api.woosignal.com/v3/paypal/return");
      expect(response.cancelUrl, "https://api.woosignal.com/v3/paypal/cancel");

      RequestOptions request = reply.requests.single;
      expect(request.uri.toString(),
          "https://api.woosignal.com/v3/paypal/payment");
      expect(request.headers["Authorization"], "Bearer app_key");
      expect(sentData(request), {
        "transactions": [
          {
            "amount": {"total": "25.00", "currency": "GBP"}
          }
        ],
        "note_to_payer": "Thanks",
      });
    });

    test('an error from WooSignal keeps its message', () async {
      reply.statusCode = 403;
      reply.data = {
        "status": "paypal_disabled",
        "message": "PayPal is not enabled for this store"
      };

      PayPalCheckoutResponse response =
          await WooSignal.instance.payPalCreatePayment(transactions: [
        {"amount": {}}
      ]);

      expect(response.isSuccessful, isFalse);
      expect(response.status, "paypal_disabled");
      expect(response.message, "PayPal is not enabled for this store");
    });

    test('no connection is an error, not a throw', () async {
      reply.offline = true;

      PayPalCheckoutResponse response =
          await WooSignal.instance.payPalCreatePayment(transactions: [
        {"amount": {}}
      ]);

      expect(response.isSuccessful, isFalse);
      expect(response.status, "network_error");
    });
  });

  group('payPalExecutePayment', () {
    test('returns the sale id and PayPal payment', () async {
      reply.data = {
        "status": "200",
        "result": {
          "sale_id": "SALE-1",
          "payment": {"id": "PAYID-1", "state": "approved"}
        }
      };

      PayPalCheckoutResponse response = await WooSignal.instance
          .payPalExecutePayment(paymentId: "PAYID-1", payerId: "PAYER123");

      expect(response.isSuccessful, isTrue);
      expect(response.saleId, "SALE-1");
      expect(response.payment, {"id": "PAYID-1", "state": "approved"});

      RequestOptions request = reply.requests.single;
      expect(request.uri.toString(),
          "https://api.woosignal.com/v3/paypal/payment/PAYID-1/execute");
      expect(sentData(request), {"payer_id": "PAYER123"});
    });

    test('the payment id is encoded into the path', () async {
      reply.data = {"status": "200", "result": {}};

      await WooSignal.instance
          .payPalExecutePayment(paymentId: "../x?y", payerId: "PAYER123");

      expect(reply.requests.single.uri.path,
          "/v3/paypal/payment/..%2Fx%3Fy/execute");
    });
  });

  group('PayPalCheckoutResponse.fromJson', () {
    test('anything but a JSON object is a network error', () {
      expect(PayPalCheckoutResponse.fromJson(null).status, "network_error");
      expect(PayPalCheckoutResponse.fromJson("<html>").status, "network_error");
    });

    test('the rate limit reply is an error with its message', () {
      PayPalCheckoutResponse response = PayPalCheckoutResponse.fromJson(
          {"error": "Too many requests, please try again shortly."});

      expect(response.isSuccessful, isFalse);
      expect(response.message, "Too many requests, please try again shortly.");
    });
  });
}
