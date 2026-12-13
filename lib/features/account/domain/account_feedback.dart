enum SupportTopic {
  technical('مشكلة في التطبيق'),
  account('الحساب وتسجيل الدخول'),
  order('طلب أو توصيل'),
  suggestion('اقتراح أو استفسار');

  const SupportTopic(this.label);
  final String label;
}

class SupportIssue {
  const SupportIssue({
    required this.topic,
    required this.description,
    this.orderNumber = '',
  });

  final SupportTopic topic;
  final String description;
  final String orderNumber;

  SupportIssue.fromJson(Map<String, dynamic> json)
    : topic = SupportTopic.values.byName(json['topic'] as String),
      description = json['description'] as String,
      orderNumber = json['orderNumber'] as String;

  Map<String, Object> toJson() => {
    'topic': topic.name,
    'description': description,
    'orderNumber': orderNumber,
  };
}

class SupportTicket {
  const SupportTicket({
    required this.reference,
    required this.subject,
    required this.issue,
    required this.createdAt,
  });

  SupportTicket.fromJson(Map<String, dynamic> json)
    : reference = json['reference'] as String,
      subject = json['subject'] as String,
      issue = SupportIssue.fromJson(json['issue'] as Map<String, dynamic>),
      createdAt = DateTime.parse(json['createdAt'] as String);

  final String reference;
  final String subject;
  final SupportIssue issue;
  final DateTime createdAt;

  Map<String, Object> toJson() => {
    'reference': reference,
    'subject': subject,
    'issue': issue.toJson(),
    'createdAt': createdAt.toIso8601String(),
  };
}

class AppExperienceReview {
  const AppExperienceReview({
    required this.stars,
    required this.comment,
    required this.updatedAt,
  });

  AppExperienceReview.fromJson(Map<String, dynamic> json)
    : stars = json['stars'] as int,
      comment = json['comment'] as String,
      updatedAt = DateTime.parse(json['updatedAt'] as String);

  final int stars;
  final String comment;
  final DateTime updatedAt;

  Map<String, Object> toJson() => {
    'stars': stars,
    'comment': comment,
    'updatedAt': updatedAt.toIso8601String(),
  };
}

class AccountFeedback {
  const AccountFeedback({this.tickets = const [], this.review});

  AccountFeedback.fromJson(Map<String, dynamic> json)
    : tickets = List.unmodifiable(
        (json['tickets'] as List).map(
          (ticket) => SupportTicket.fromJson(ticket as Map<String, dynamic>),
        ),
      ),
      review = json['review'] == null
          ? null
          : AppExperienceReview.fromJson(
              json['review'] as Map<String, dynamic>,
            );

  final List<SupportTicket> tickets;
  final AppExperienceReview? review;

  Map<String, Object?> toJson() => {'tickets': tickets, 'review': review};
}
