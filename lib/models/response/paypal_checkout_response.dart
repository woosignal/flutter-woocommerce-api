// Copyright (c) 2026, WooSignal Ltd.
// All rights reserved.
//
// Redistribution and use in source and binary forms are permitted
// provided that the above copyright notice and this paragraph are
// duplicated in all such forms and that any documentation,
// advertising materials, and other materials related to such
// distribution and use acknowledge that the software was developed
// by the WooSignal. The name of the
// WooSignal may not be used to endorse or promote products derived
// from this software without specific prior written permission.
// THIS SOFTWARE IS PROVIDED ``AS IS'' AND WITHOUT ANY EXPRESS OR
// IMPLIED WARRANTIES, INCLUDING, WITHOUT LIMITATION, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE.

/// WooSignal's answer to a PayPal checkout request.
///
/// WooSignal makes the PayPal calls with the store's PayPal credentials, so
/// the PayPal secret never has to be in the app.
///
/// After `payPalCreatePayment`: open [approvalUrl] for the buyer, then watch
/// for [returnUrl] (approved, with a `PayerID` query parameter) or
/// [cancelUrl] (cancelled).
///
/// After `payPalExecutePayment`: [saleId] is the PayPal sale to send as the
/// order's transaction id, and [payment] is PayPal's executed payment.
class PayPalCheckoutResponse {
  /// "200" when WooSignal completed the request, otherwise an error code
  /// such as `paypal_disabled`, `paypal_credentials`, `paypal_error` or
  /// `network_error`.
  final String status;

  /// Why the request failed, when it did.
  final String? message;

  final String? paymentId;
  final String? approvalUrl;
  final String? returnUrl;
  final String? cancelUrl;
  final String? saleId;
  final Map<String, dynamic>? payment;

  const PayPalCheckoutResponse({
    required this.status,
    this.message,
    this.paymentId,
    this.approvalUrl,
    this.returnUrl,
    this.cancelUrl,
    this.saleId,
    this.payment,
  });

  /// A failed request, when WooSignal could not be reached or replied with
  /// something other than JSON.
  const PayPalCheckoutResponse.networkError()
      : this(
            status: "network_error",
            message: "Unable to reach WooSignal, please try again shortly.");

  /// Builds the response from WooSignal's JSON reply.
  factory PayPalCheckoutResponse.fromJson(dynamic json) {
    if (json is! Map) {
      return const PayPalCheckoutResponse.networkError();
    }

    dynamic result = json['result'];
    Map resultMap = result is Map ? result : const {};
    dynamic payment = resultMap['payment'];

    return PayPalCheckoutResponse(
      status: json['status']?.toString() ?? "error",
      message: json['message']?.toString() ?? json['error']?.toString(),
      paymentId: resultMap['payment_id']?.toString(),
      approvalUrl: resultMap['approval_url']?.toString(),
      returnUrl: resultMap['return_url']?.toString(),
      cancelUrl: resultMap['cancel_url']?.toString(),
      saleId: resultMap['sale_id']?.toString(),
      payment: payment is Map ? Map<String, dynamic>.from(payment) : null,
    );
  }

  /// Whether WooSignal completed the request.
  bool get isSuccessful => status == "200";

  @override
  String toString() =>
      "PayPalCheckoutResponse(status: $status, message: $message, paymentId: $paymentId, saleId: $saleId)";
}
