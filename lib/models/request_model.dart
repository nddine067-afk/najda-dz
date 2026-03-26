class RequestModel {
  final String id;
  final String clientName;
  final String phone;
  final String carType;
  final String problem;
  final String description;
  final String location;

  String status;

  RequestModel({
    required this.id,
    required this.clientName,
    required this.phone,
    required this.carType,
    required this.problem,
    required this.description,
    required this.location,
    this.status = 'Request Sent',
  });
}