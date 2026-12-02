import 'package:flutter/material.dart';
import '../core/i18n.dart';

import '../models/models.dart';
import '../state/session_scope.dart';
import '../theme.dart';
import '../widgets/vm_widgets.dart';
import 'history_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<AnalysisSummary>> _future;

  @override
  void initState() {
    super.initState();
    _future = SessionScope.read(context).loadHistory();
  }

  void _reload() {
    setState(() {
      _future = SessionScope.read(context).loadHistory();
    });
  }

  String _date(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(value.day)}/${two(value.month)} ${two(value.hour)}:${two(value.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('السجل')),
        actions: [
          IconButton(
            tooltip: tr('تحديث'),
            iconSize: 28,
            icon: Icon(Icons.refresh),
            onPressed: _reload,
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<AnalysisSummary>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Center(child: LoadingState(label: tr('بجيب السجل…')));
            }
            if (snapshot.hasError) {
              final err = snapshot.error;
              final msg = err is ApiException
                  ? err.spokenFor(SessionScope.read(context).language)
                  : tr('مقدرتش أجيب السجل.');
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [ErrorBanner(message: msg, onRetry: _reload)],
              );
            }
            final items = snapshot.data ?? <AnalysisSummary>[];
            if (items.isEmpty) {
              return Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    tr('لسه مفيش حاجة في السجل.\nصور أول صورة من شاشة المساعدة.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 19, color: VmColors.textDim),
                  ),
                ),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
              itemCount: items.length,
              separatorBuilder: (_, __) => SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                return Semantics(
                  button: true,
                  label: '${item.question.isEmpty ? 'وصف' : item.question}. ${item.preview}',
                  child: Material(
                    color: VmColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => HistoryDetailScreen(analysisId: item.id),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  item.question.isEmpty ? Icons.visibility : Icons.help_outline,
                                  color: VmColors.accent,
                                  size: 24,
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    item.question.isEmpty ? tr('وصف مشهد') : item.question,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 18, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  _date(item.createdAt),
                                  style: TextStyle(fontSize: 13, color: VmColors.textDim),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                            Text(
                              item.preview,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 16, color: VmColors.textDim),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
