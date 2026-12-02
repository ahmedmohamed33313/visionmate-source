import 'package:flutter/material.dart';
import '../core/i18n.dart';

import '../models/models.dart';
import '../state/session_scope.dart';
import '../theme.dart';
import '../widgets/vm_widgets.dart';

class HistoryDetailScreen extends StatefulWidget {
  HistoryDetailScreen({super.key, required this.analysisId});

  final int analysisId;

  @override
  State<HistoryDetailScreen> createState() => _HistoryDetailScreenState();
}

class _HistoryDetailScreenState extends State<HistoryDetailScreen> {
  late Future<Analysis?> _future;

  @override
  void initState() {
    super.initState();
    _future = SessionScope.read(context).loadAnalysis(widget.analysisId);
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('تفاصيل'))),
      body: SafeArea(
        child: FutureBuilder<Analysis?>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Center(child: LoadingState(label: tr('بجيب التفاصيل…')));
            }
            final item = snapshot.data;
            if (item == null) {
              return Center(child: Text(tr('مش لاقي العنصر ده.')));
            }
            return ListView(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                if (item.question.isNotEmpty) ...[
                  SectionTitle(tr('سؤالك')),
                  Text(item.question, style: TextStyle(fontSize: 20)),
                  SizedBox(height: 20),
                ],
                SectionTitle(tr('الوصف')),
                Container(
                  padding: EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: VmColors.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item.description.isEmpty ? item.errorMessage : item.description,
                    style: TextStyle(fontSize: 20, height: 1.6),
                  ),
                ),
                SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => session.speech.speak(item.description, urgent: true, natural: true),
                  icon: Icon(Icons.volume_up, size: 26),
                  label: Text(tr('اسمع تاني')),
                ),
                SizedBox(height: 20),
                Text(
                  tr('المصدر') + ': ${item.provider} · ${item.model} · ${item.latencyMs}ms',
                  style: TextStyle(fontSize: 13, color: VmColors.textDim),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
