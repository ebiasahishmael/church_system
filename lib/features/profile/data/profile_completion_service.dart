import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileCompletionService {
  ProfileCompletionService._();

  static Future<Map<String, dynamic>> loadMyProfile() async {
    return await Supabase.instance.client
        .from('profiles')
        .select()
        .eq('id', Supabase.instance.client.auth.currentUser!.id)
        .single();
  }

  static bool isComplete(Map<String, dynamic> profile) {
    final fullName = profile['full_name'] as String? ?? '';
    final phone = profile['phone'] as String? ?? '';

    return fullName.trim().isNotEmpty &&
        phone.trim().isNotEmpty &&
        profile['home_branch_id'] != null &&
        profile['member_category'] != null;
  }
}
