import 'dart:async';
import 'package:flutter_paypal/flutter_paypal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_course_app/Features/Payments/payment_services.dart';

Future<String> initiatePaypalPayment(
    BuildContext context, String amount, String shippingAmount) {
  PaymentServices.handleDeppLink();
  Completer<String> completer = Completer<String>();
  Navigator.push(
      context,
      MaterialPageRoute(
          builder: (context) => UsePaypal(
                sandboxMode: true,
                clientId:
                    'BAAbYYh1x7HeCmupisr6giptCEOeA5JChWzZOjdKn-SKjA8h-kX5UiE2s61vSI3yazjq3SJrhaqoZ42wD8',
                secretKey:
                    'EG8N-Kujj0PfEeCy-fLLlrQKLoeKbh_IdU-yh99aNk0R7Sybq5If0gR5TN58rsHd2d81dBrIf0CTvHUF',
                returnURL: "dynamicpollsapp://paypal-success",
                cancelURL: "dynamicpollsapp://paypal-cancel",
                transactions: [
                  {
                    "amount": {
                      "total": amount,
                      "currency": "USD",
                      "details": {
                        "subtotal": amount,
                        "shipping": shippingAmount,
                        "shipping_discount": 0
                      }
                    },
                    "description": "Premium Subscription",
                  }
                ],
                note: "Contact us for any questions",
                onSuccess: (Map params) async {
                  PaymentServices.paypalErrorMessage = "";
                  String paymentId = params['paymentId'];
                  completer.complete(paymentId);
                },
                onError: (error) {
                  String errorMessage = error.toString();
                  if (errorMessage.contains("TRANSACTION_REFUSED")) {
                    PaymentServices.paypalErrorMessage =
                        "Your transaction was declined. Please try a different card.";
                  } else if (errorMessage.contains("INTERNAL_SERVER_ERROR")) {
                    PaymentServices.paypalErrorMessage =
                        "Paypal is experiencing issues. Please try again later.";
                  } else {
                    PaymentServices.paypalErrorMessage =
                        "We were unable to process your payment.";
                  }
                  completer.complete("failed");
                },
                onCancel: (params) {
                  completer.complete("failed");
                },
              )));
  return completer.future;
}// UsePaypal // MaterialPageRoute