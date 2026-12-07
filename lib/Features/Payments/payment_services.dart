import 'package:app_links/app_links.dart';

class PaymentServices {
  static final AppLinks _appLinks = AppLinks();
  static String paypalErrorMessage = "";
  static void handleDeppLink() async {
    final Uri? initialUri = await _appLinks.getInitialLink();
    if (initialUri != null) {
      processLink(initialUri);
    }
    _appLinks.uriLinkStream.listen((Uri uri) {
      processLink(uri);
    }, onError: (err) {});
  }

  static void processLink(Uri initialUri) {
    if (initialUri.host == "paypal-success") {
      print("payment Successful");
    } else if (initialUri.host == "paypal-cancel") {
      print("payment cancelled");
    }
  }
}
