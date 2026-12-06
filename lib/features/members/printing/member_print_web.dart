import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'member_print_report.dart';

MemberPrintWindow? openMemberPrintWindow() {
  final target = web.window.open('about:blank', '_blank');
  return target == null ? null : _WebMemberPrintWindow(target);
}

class _WebMemberPrintWindow implements MemberPrintWindow {
  _WebMemberPrintWindow(this.target) {
    progress('Loading the member register…');
  }
  final web.Window target;
  @override
  bool get isClosed => target.closed;
  web.Document get doc => target.document;
  web.Element element(String tag, String text) {
    final node = doc.createElement(tag);
    node.textContent = text;
    return node;
  }

  web.HTMLElement get body {
    if (doc.body != null) return doc.body!;
    final node = doc.createElement('body') as web.HTMLElement;
    doc.documentElement!.appendChild(node);
    return node;
  }

  void _base(String css) {
    doc.title = 'Miracle Manna Church - Members';
    body.textContent = '';
    final style = element('style', css);
    (doc.head ?? doc.documentElement!).appendChild(style);
  }

  @override
  void progress(String message) {
    if (isClosed) return;
    _base('body{font:16px Arial,sans-serif;color:#153343;padding:28px}');
    body.appendChild(element('h1', 'Miracle Manna Church'));
    body.appendChild(element('p', message));
  }

  @override
  void error(String message) {
    if (isClosed) return;
    progress(message);
    body.appendChild(
      element('p', 'Close this window and try again from the Members page.'),
    );
  }

  @override
  void render(MemberPrintReport report) {
    if (isClosed) return;
    final full = report.layout == MemberPrintLayout.fullTable;
    _base('''
      @page { size: ${full ? 'A3' : 'A4'} landscape; margin:10mm; }
      *{box-sizing:border-box}
      body{font-family:Arial,"Noto Sans",sans-serif;color:#153343;margin:24px;font-size:${full ? '11' : '12'}px}
      h1{font-size:21px;margin:0 0 6px}h2{font-size:16px;margin:18px 0 10px}
      .meta{color:#526777;font-size:11px;margin:5px 0 14px}
      .toolbar{display:flex;gap:12px;align-items:center;padding:14px;background:#edf7fb;margin:0 0 20px}
      button{padding:10px 16px;border:1px solid #1198cc;border-radius:8px;background:white;color:#153343;cursor:pointer}
      table{border-collapse:collapse;width:100%;table-layout:fixed}
      th,td{border:1px solid #b9c8d1;padding:6px;vertical-align:top;white-space:pre-wrap;overflow-wrap:anywhere;line-height:1.35}
      th{background:#eaf6fb;text-align:left;font-weight:bold}
      tbody tr:nth-child(even){background:#f8fafb}
      thead{display:table-header-group}tr{break-inside:avoid;page-break-inside:avoid}
      section+section{margin-top:32px}
      @media print{
        body{margin:0;font-size:${full ? '10' : '11'}px}
        .toolbar{display:none!important}
        section+section{break-before:page;page-break-before:always;margin-top:0}
        th{background:#eaf6fb!important;print-color-adjust:exact;-webkit-print-color-adjust:exact}
      }
    ''');
    final toolbar = element('div', '')..className = 'toolbar';
    final print = element('button', 'Print / Save as PDF');
    print.addEventListener(
      'click',
      ((web.Event event) {
        target.focus();
        target.print();
      }).toJS,
    );
    final close = element('button', 'Close');
    close.addEventListener(
      'click',
      ((web.Event event) {
        target.close();
      }).toJS,
    );
    toolbar.appendChild(print);
    toolbar.appendChild(close);
    toolbar.appendChild(
      element('span', 'Choose ${full ? 'A3' : 'A4'} landscape.'),
    );
    body.appendChild(toolbar);
    body.appendChild(element('h1', 'Miracle Manna Church - Member register'));
    final time = report.generatedAt;
    final stamp =
        '${time.day}/${time.month}/${time.year} '
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} GMT';
    body.appendChild(
      element(
        'p',
        '${report.count} members | Generated $stamp | '
            '${report.search.isEmpty ? 'All members you can access' : 'Search: ${report.search}'}',
      )..className = 'meta',
    );
    body.appendChild(
      element(
        'p',
        'Confidential - church administration. '
            'Long details continue on additional rows with the same member number.',
      )..className = 'meta',
    );
    for (final section in report.sections) {
      final container = element('section', '');
      container.appendChild(element('h2', section.title));
      final table = element('table', '');
      final cols = element('colgroup', '');
      final weights = section.headers
          .map(
            (label) => switch (label) {
              '#' => 0.35,
              'Member' => 1.5,
              'Family / dependants' => 2.3,
              'Groups' => 1.8,
              'Email' => 1.8,
              'Address' => 1.7,
              'Occupation / school' => 1.4,
              _ => 1.0,
            },
          )
          .toList();
      final sum = weights.fold<double>(0, (a, b) => a + b);
      for (final weight in weights) {
        final col = doc.createElement('col') as web.HTMLTableColElement;
        col.style.width = '${weight / sum * 100}%';
        cols.appendChild(col);
      }
      table.appendChild(cols);
      final head = element('thead', '');
      final header = element('tr', '');
      for (final label in section.headers) {
        header.appendChild(element('th', label));
      }
      head.appendChild(header);
      table.appendChild(head);
      final rows = element('tbody', '');
      for (final values in section.rows) {
        final row = element('tr', '');
        for (final value in values) {
          row.appendChild(element('td', value));
        }
        rows.appendChild(row);
      }
      table.appendChild(rows);
      container.appendChild(table);
      body.appendChild(container);
    }
    target.focus();
    target.requestAnimationFrame(
      ((double time) {
        if (!isClosed) target.print();
      }).toJS,
    );
  }
}
