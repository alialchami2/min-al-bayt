import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/account_feedback.dart';

const whatsAppSupportNumber = '+4917643823000';

String supportMessage(SupportIssue issue) => [
  'مرحباً فريق دعم من البيت، بحتاج مساعدتكم.',
  'بخصوص ${issue.topic.label}',
  if (issue.orderNumber.isNotEmpty) 'رقم الطلب · ${issue.orderNumber}',
  'التفاصيل · ${issue.description.isEmpty ? '[اكتب شو صار هون]' : issue.description}',
].join('\n');

Uri whatsAppSupportLink(String message) => Uri.parse(
  'https://wa.me/${whatsAppSupportNumber.substring(1)}?text=${Uri.encodeComponent(message)}',
);

final whatsAppLauncherProvider = Provider<Future<bool> Function(Uri)>((ref) {
  return (uri) => launchUrl(
    uri,
    mode: LaunchMode.externalApplication,
    webOnlyWindowName: '_blank',
  );
});
