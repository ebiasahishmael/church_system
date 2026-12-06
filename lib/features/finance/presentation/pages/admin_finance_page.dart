import 'package:flutter/material.dart';

import 'admin_giving_page.dart';
import 'finance_ledger_page.dart';
import 'admin_transfer_accounts_page.dart';

class AdminFinancePage extends StatelessWidget {
  const AdminFinancePage({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(
      children: [
        Material(
          color: Colors.white,
          child: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Giving payments'),
              Tab(text: 'Income & expenses'),
              Tab(text: 'Transfer accounts'),
            ],
          ),
        ),
        const Expanded(
          child: TabBarView(
            children: [
              AdminGivingPage(),
              FinanceLedgerPage(),
              AdminTransferAccountsPage(),
            ],
          ),
        ),
      ],
    ),
  );
}
