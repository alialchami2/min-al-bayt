import 'package:url_launcher/url_launcher.dart';

Uri googleMapsSearchUrl(String query) =>
    Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query});

Future<bool> openGoogleMaps(String query) => launchUrl(
  googleMapsSearchUrl(query),
  mode: LaunchMode.externalApplication,
  webOnlyWindowName: '_blank',
);
