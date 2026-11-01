import 'package:flutter/material.dart';

import 'leads_models.dart';

/// Book or move a visit: written in the next part of step 3.
class BookVisitPage extends StatelessWidget {
  const BookVisitPage({super.key, required this.page, this.booking});

  final LeadPage page;
  final VisitBooking? booking;

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Book a visit')));
}
