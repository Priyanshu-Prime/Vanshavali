import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../models/family_member.dart';

class SupabaseService {
  /// Test-only seam: every method in this class goes through [client]
  /// rather than `Supabase.instance.client` directly, so a test can swap in
  /// a mocktail `MockSupabaseClient` here instead of needing a live
  /// Supabase.initialize() call. SupabaseService is intentionally kept
  /// fully static (touched from dozens of call sites across the app) rather
  /// than converted to an injectable instance — this single field is the
  /// minimal seam needed to make it mockable without that larger refactor.
  /// Always null in production. Reset to null after each test.
  @visibleForTesting
  static SupabaseClient? debugClientOverride;

  static SupabaseClient get client =>
      debugClientOverride ?? Supabase.instance.client;

  /// Hard ceiling on any single network round-trip. On this app's target
  /// rural 2G connections the radio can be "up" while throughput stalls, so a
  /// request otherwise hangs forever and the UI spins with no way out. Capping
  /// it makes a stall surface as a TimeoutException instead — friendlyErrorMessage
  /// already maps that to the "check your connection / took too long" message,
  /// and every provider fetch path already falls back to the Hive cache on a
  /// thrown error, so a timeout degrades to cached data exactly like offline.
  static const Duration networkTimeout = Duration(seconds: 15);

  /// Wraps a Supabase call with [networkTimeout]. Postgrest query builders
  /// implement Future, so both `.rpc(...)` futures and `.from(...).select()`
  /// builder chains can be passed straight in.
  static Future<T> _t<T>(Future<T> op) => op.timeout(networkTimeout);

  static User? get currentUser => client.auth.currentUser;
  
  static bool get isAuthenticated => currentUser != null;

  // Initialize Supabase
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
    );
  }

  // ==================== AUTH ====================

  /// Sign in with magic link (email)
  static Future<void> signInWithMagicLink(String email) async {
    await client.auth.signInWithOtp(
      email: email,
      emailRedirectTo: SupabaseConfig.redirectUrl,
    );
  }

  /// Completes a magic-link / password-recovery sign-in by exchanging the auth
  /// code carried on the incoming deep-link [uri] for a real session.
  ///
  /// We do this explicitly instead of relying on supabase_flutter's automatic
  /// deep-link handler, which is unreliable on a COLD start (app was killed and
  /// launched by tapping the email link) — the exact "the link opens the app
  /// but I'm still not logged in" symptom. On success the SDK emits a
  /// `signedIn` event that AuthProvider already listens for. Safe to call even
  /// if the SDK also handled it: the single-use code just fails the second
  /// exchange, which the caller treats as already-signed-in.
  static Future<void> completeSignInFromUrl(Uri uri) async {
    await client.auth.getSessionFromUrl(uri);
  }

  /// Sign up with email and password.
  ///
  /// Supabase's `signUp()` does not cleanly error when the email already has
  /// an account (e.g. from a prior magic-link login) — this is deliberate
  /// anti-enumeration behavior on Supabase's end: it silently attaches the
  /// new password to the EXISTING auth user and returns a normal-looking
  /// success. Left unchecked, this app previously treated that as a fresh
  /// signup and routed to profile creation, producing a second
  /// `family_members` row for the same `auth_user_id` — a real incident,
  /// see docs/claude_handoff. An empty `identities` list on the returned
  /// user is Supabase's documented signal that no new identity was created,
  /// i.e. the email was already registered; treat that as a hard failure.
  static Future<AuthResponse> signUpWithEmail(String email, String password) async {
    final response = await client.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: SupabaseConfig.redirectUrl,
    );
    if (response.user != null && (response.user!.identities?.isEmpty ?? true)) {
      throw const AuthException('vanshavali_email_already_registered');
    }
    return response;
  }

  /// Set or change the password for the currently signed-in user. Used to
  /// let a magic-link-only account (no password ever set) gain password
  /// login, via the Settings screen — never via the public signup screen,
  /// which must only ever create brand-new accounts (see [signUpWithEmail]).
  static Future<void> updatePassword(String newPassword) async {
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }

  /// Sign in with email and password
  static Future<AuthResponse> signInWithEmail(String email, String password) async {
    return await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Sign out
  static Future<void> signOut() async {
    await client.auth.signOut();
  }

  /// Reset password
  static Future<void> resetPassword(String email) async {
    await client.auth.resetPasswordForEmail(
      email,
      redirectTo: SupabaseConfig.redirectUrl,
    );
  }

  // ---- Phone OTP (Supabase generates/verifies the code; the Send SMS Hook
  // delivers it). [phone] is always E.164 from utils/phone_number.dart.

  /// Sends a 6-digit sign-in code by SMS. Creates the account if new.
  static Future<void> sendPhoneOtp(String phone) =>
      client.auth.signInWithOtp(phone: phone);

  static Future<AuthResponse> verifyPhoneOtp(String phone, String code) =>
      client.auth.verifyOTP(phone: phone, token: code, type: OtpType.sms);

  /// "I already have an account": emails a code to an EXISTING account only.
  /// Doesn't touch the current (phone) session.
  static Future<void> sendExistingAccountEmailCode(String email) =>
      client.auth.signInWithOtp(email: email, shouldCreateUser: false);

  /// Moves the current phone onto the email account (Edge Function
  /// link-phone-to-account; the SDK attaches the phone session's JWT) and
  /// adopts the email account's session it returns.
  static Future<AuthResponse> linkPhoneToAccount(String email, String code) async {
    final res = await client.functions.invoke(
      'link-phone-to-account',
      body: {'email': email, 'token': code},
    );
    final data = res.data as Map<String, dynamic>;
    return client.auth.setSession(data['refresh_token'] as String);
  }

  /// Adds a phone to the signed-in account: SMS code, then [verifyAddedPhone].
  static Future<void> requestAddPhone(String phone) =>
      client.auth.updateUser(UserAttributes(phone: phone));

  static Future<AuthResponse> verifyAddedPhone(String phone, String code) =>
      client.auth.verifyOTP(phone: phone, token: code, type: OtpType.phoneChange);

  /// Adds an email to the signed-in account: the email carries a code and a
  /// link; either confirms it ([verifyAddedEmail] for the code).
  static Future<void> requestAddEmail(String email) => client.auth.updateUser(
        UserAttributes(email: email),
        emailRedirectTo: SupabaseConfig.redirectUrl,
      );

  static Future<AuthResponse> verifyAddedEmail(String email, String code) =>
      client.auth.verifyOTP(email: email, token: code, type: OtpType.emailChange);

  /// Listen to auth state changes
  static Stream<AuthState> get authStateChanges => client.auth.onAuthStateChange;

  // ==================== FAMILY MEMBERS ====================

  /// Get current user's family member profile
  static Future<FamilyMember?> getCurrentUserProfile() async {
    if (currentUser == null) return null;
    
    final response = await _t(client
        .from('family_members')
        .select()
        .eq('auth_user_id', currentUser!.id)
        .maybeSingle());

    if (response == null) return null;
    return FamilyMember.fromJson(response);
  }

  /// Create a new family member
  static Future<FamilyMember> createFamilyMember(FamilyMember member) async {
    final response = await _t(client
        .from('family_members')
        .insert(member.toJson())
        .select()
        .single());

    return FamilyMember.fromJson(response);
  }

  /// Update a family member
  static Future<FamilyMember> updateFamilyMember(FamilyMember member) async {
    final response = await _t(client
        .from('family_members')
        .update(member.toJson())
        .eq('id', member.id)
        .select()
        .single());

    return FamilyMember.fromJson(response);
  }

  /// Upload (or replace) a member's avatar and return its public URL.
  ///
  /// Path is `memberId/avatar.jpg` — the storage RLS (migration 016) gates
  /// writes by can_edit_family_member on that first path segment. upsert:true
  /// overwrites any prior photo. A cache-busting ?v= query param is appended
  /// so CachedNetworkImage doesn't keep showing the stale previous image after
  /// a replace (the URL is otherwise identical across uploads).
  static Future<String> uploadAvatar(String memberId, Uint8List bytes) async {
    final path = '$memberId/avatar.jpg';
    await _t(client.storage.from('avatars').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
        ));
    final url = client.storage.from('avatars').getPublicUrl(path);
    return '$url?v=${DateTime.now().millisecondsSinceEpoch}';
  }

  /// Attach (or with null, detach) a member's photo without touching any other
  /// column — so a photo change on Edit Profile sticks even if the user backs
  /// out without pressing Save (seen on prod: uploaded file, row never linked).
  static Future<void> setAvatarUrl(String memberId, String? url) async {
    await _t(client
        .from('family_members')
        .update({'avatar_url': url})
        .eq('id', memberId)
        .select('id')
        .single());
  }

  /// Get family member by ID
  static Future<FamilyMember?> getFamilyMemberById(String id) async {
    final response = await _t(client
        .from('family_members')
        .select()
        .eq('id', id)
        .maybeSingle());

    if (response == null) return null;
    return FamilyMember.fromJson(response);
  }

  /// Get ego-centric network (member + parents + all spouses + children +
  /// siblings). Delegates entirely to the `get_ego_network` RPC so the graph
  /// logic (including multi-spouse traversal) lives in one place, server-side,
  /// instead of being duplicated/drifting between SQL and Dart.
  static Future<List<FamilyMember>> getEgoCentricNetwork(String memberId) async {
    final response = await _t(client.rpc(
      'get_ego_network',
      params: {'center_member_id': memberId},
    ));

    return (response as List)
        .map((json) => FamilyMember.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Multi-generation ancestor set for the Pedigree view, via the
  /// `get_ancestor_chain` RPC (see migration 005). get_ego_network above
  /// only ever returns one generation of parents by design — nowhere near
  /// enough to resolve a "father's father's father" pedigree chain — so the
  /// pedigree screen needs this separate, deeper fetch instead. Returns both
  /// the paternal and maternal branches so switching the Paternal/Maternal
  /// toggle client-side doesn't need a re-fetch.
  static Future<List<FamilyMember>> getAncestorChain(
    String memberId, {
    int maxGenerations = 6,
  }) async {
    final response = await _t(client.rpc(
      'get_ancestor_chain',
      params: {
        'center_member_id': memberId,
        'max_generations': maxGenerations,
      },
    ));

    return (response as List)
        .map((json) => FamilyMember.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Get children of a member
  static Future<List<FamilyMember>> getChildren(String memberId) async {
    final response = await client
        .from('family_members')
        .select()
        .or('father_id.eq.$memberId,mother_id.eq.$memberId');

    return (response as List)
        .map((json) => FamilyMember.fromJson(json))
        .toList();
  }

  /// Get siblings of a member
  static Future<List<FamilyMember>> getSiblings(String memberId) async {
    final member = await getFamilyMemberById(memberId);
    if (member == null) return [];

    if (member.fatherId == null && member.motherId == null) return [];

    String filter = '';
    if (member.fatherId != null) {
      filter = 'father_id.eq.${member.fatherId}';
    }
    if (member.motherId != null) {
      if (filter.isNotEmpty) filter += ',';
      filter += 'mother_id.eq.${member.motherId}';
    }

    final response = await client
        .from('family_members')
        .select()
        .or(filter)
        .neq('id', memberId);

    return (response as List)
        .map((json) => FamilyMember.fromJson(json))
        .toList();
  }

  /// Search family members
  static Future<List<FamilyMember>> searchFamilyMembers(String query) async {
    final response = await _t(client
        .from('family_members')
        .select()
        .or('first_name_en.ilike.%$query%,last_name_en.ilike.%$query%,first_name_gu.ilike.%$query%,last_name_gu.ilike.%$query%')
        .limit(AppConfig.pageSize));

    return (response as List)
        .map((json) => FamilyMember.fromJson(json))
        .toList();
  }

  /// Fetches one page of the whole-database member list, ordered stably by
  /// last name, first name, then id — all A→Z (so [range] windows don't
  /// overlap or skip rows across pages). Backs the Directory "Everyone" tab's
  /// infinite scroll. RLS (migration 006) already lets any authenticated user
  /// SELECT every row, so this needs no new policy. Keep [limit] under
  /// Supabase's max_rows cap.
  static Future<List<FamilyMember>> getMembersPage({
    int limit = 50,
    int offset = 0,
  }) async {
    final response = await _t(client
        .from('family_members')
        .select()
        // postgrest-dart's order() defaults to DESCENDING — spell out A→Z.
        .order('last_name_en', ascending: true)
        .order('first_name_en', ascending: true)
        .order('id', ascending: true)
        .range(offset, offset + limit - 1));

    return (response as List)
        .map((json) => FamilyMember.fromJson(json))
        .toList();
  }

  /// Get all spouses (current or former) of a given member, plus any
  /// co-parent implied by a shared child even if never explicitly linked.
  static Future<List<FamilyMember>> getSpousesOf(String memberId) async {
    final spouseIds = <String>{};

    // 1. Explicit spousal links (supports multiple, e.g. remarriage)
    for (final link in await getSpouseLinksFor([memberId])) {
      spouseIds.add(link.otherId(memberId));
    }

    // 2. Co-parents: find children of this member, collect the other parent
    // (covers data entered before a spousal link was made explicit)
    final childrenResponse = await client
        .from('family_members')
        .select('father_id, mother_id')
        .or('father_id.eq.$memberId,mother_id.eq.$memberId');

    for (var row in (childrenResponse as List)) {
      final fid = row['father_id'] as String?;
      final mid = row['mother_id'] as String?;
      if (fid != null && fid != memberId) spouseIds.add(fid);
      if (mid != null && mid != memberId) spouseIds.add(mid);
    }

    if (spouseIds.isEmpty) return [];

    final spouseResponse = await client
        .from('family_members')
        .select()
        .inFilter('id', spouseIds.toList());

    return (spouseResponse as List)
        .map((json) => FamilyMember.fromJson(json))
        .toList();
  }

  /// Get spousal-link edges touching any of the given member ids. Used to
  /// figure out which members in an already-fetched set are each other's
  /// spouses (the flat member list alone doesn't say — unlike father/mother,
  /// spouse is no longer a field on FamilyMember).
  static Future<List<SpouseLink>> getSpouseLinksFor(List<String> memberIds) async {
    if (memberIds.isEmpty) return [];

    final idList = memberIds.join(',');
    final response = await _t(client
        .from('spouse_relationships')
        .select('member_id, spouse_id')
        .or('member_id.in.($idList),spouse_id.in.($idList)'));

    return (response as List)
        .map((json) => SpouseLink.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Link two members as spouses. Safe to call even if they're already
  /// linked — the unique pair constraint makes this idempotent.
  static Future<void> addSpouseLink(String memberId, String spouseId) async {
    try {
      await client.from('spouse_relationships').insert({
        'member_id': memberId,
        'spouse_id': spouseId,
      });
    } on PostgrestException catch (e) {
      // 23505 = unique_violation — the pair is already linked, not an error.
      if (e.code != '23505') rethrow;
    }
  }

  /// Remove a spousal link between two members, regardless of which side
  /// was originally stored as member_id vs spouse_id.
  static Future<void> removeSpouseLink(String memberId, String spouseId) async {
    await client
        .from('spouse_relationships')
        .delete()
        .or('and(member_id.eq.$memberId,spouse_id.eq.$spouseId),'
            'and(member_id.eq.$spouseId,spouse_id.eq.$memberId)');
  }

  /// Get every spousal link. Only for the explicit "Full Sync" / offline-prep
  /// path (see SyncService) — the table is small (one row per marriage across
  /// the whole tree, not per person), so this is a deliberate bulk read, not
  /// the routine per-view fetch that ego-network loading must avoid.
  static Future<List<SpouseLink>> getAllSpouseLinks() async {
    final response = await client.from('spouse_relationships').select('member_id, spouse_id');
    return (response as List)
        .map((json) => SpouseLink.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Claim a profile (link auth user to existing family member).
  ///
  /// Goes through the `claim_profile` RPC (migration 001) rather than a
  /// direct table UPDATE — the direct-write version used to skip the "user
  /// already has a profile" guard the RPC enforces, letting a user who
  /// already has one claim a second, producing exactly the kind of
  /// duplicate-profile row a past incident already hit once. The RPC raises
  /// a PostgrestException (not a null return) on either failure case
  /// ("already has a profile" / "not found or already claimed") — callers
  /// already wrap this in try/catch (see AuthProvider.claimProfile).
  static Future<FamilyMember?> claimProfile(String memberId) async {
    if (currentUser == null) return null;

    final response = await _t(client.rpc(
      'claim_profile',
      params: {'profile_id': memberId},
    ));

    if (response == null) return null;
    return FamilyMember.fromJson(response as Map<String, dynamic>);
  }

  /// Fetches the entire connected family component reachable from [rootId] —
  /// parents, children, and spouses, transitively — via get_connected_tree
  /// (migration 014). This is the whole-tree view's data source and the basis
  /// for cross-tree isolation: a family that isn't connected to [rootId] never
  /// appears here. Unlike the ego network this is intentionally the full
  /// component, so callers should use it only for the dedicated whole-tree view,
  /// not the routine per-node navigation.
  static Future<List<FamilyMember>> getConnectedTree(String rootId) async {
    final response =
        await _t(client.rpc('get_connected_tree', params: {'root': rootId}));
    return (response as List)
        .map((json) => FamilyMember.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Link family members.
  ///
  /// [autoLinkSpouse] controls the father<->mother convenience link: when you
  /// add a parent to a member who already has the other parent, they're assumed
  /// married and linked as spouses. Pass false for a STEP-parent (a parent from
  /// a different marriage), so the two parents are NOT linked as a couple.
  static Future<void> linkFamilyMembers({
    required String memberId,
    required String relatedMemberId,
    required RelationType relationType,
    bool autoLinkSpouse = true,
  }) async {
    switch (relationType) {
      // Father/mother also go through set_member_parents (not a direct
      // UPDATE) so every parent write shares its one-to-one guard: since
      // migration 018 it refuses to REPLACE an existing different parent
      // ('vanshavali_parent_already_set') instead of silently re-parenting.
      case RelationType.father:
        await client.rpc('set_member_parents',
            params: {'p_child': memberId, 'p_father': relatedMemberId});
        // Auto-link spouse between father and existing mother (unless step-parent)
        final memberAfterFather = await getFamilyMemberById(memberId);
        if (autoLinkSpouse && memberAfterFather?.motherId != null) {
          await _ensureSpouseLink(relatedMemberId, memberAfterFather!.motherId!);
        }
        break;
      case RelationType.mother:
        await client.rpc('set_member_parents',
            params: {'p_child': memberId, 'p_mother': relatedMemberId});
        // Auto-link spouse between mother and existing father (unless step-parent)
        final memberAfterMother = await getFamilyMemberById(memberId);
        if (autoLinkSpouse && memberAfterMother?.fatherId != null) {
          await _ensureSpouseLink(memberAfterMother!.fatherId!, relatedMemberId);
        }
        break;
      case RelationType.spouse:
        await addSpouseLink(memberId, relatedMemberId);
        break;
      case RelationType.child:
        // Sets a parent pointer on the CHILD's row — which is the write that
        // *creates* the parent-child edge. That can't go through a direct table
        // UPDATE: migration 010's RLS policy authorizes an edit by reading the
        // row's CURRENT relationships, and at this instant the child has none,
        // so RLS silently filters the row out (0 rows, no error) and the link
        // is lost. Route it through set_member_parents (migration 011), a
        // SECURITY DEFINER RPC that still enforces "own row or unclaimed node".
        final currentMember = await getFamilyMemberById(memberId);
        await client.rpc('set_member_parents', params: {
          'p_child': relatedMemberId,
          if (currentMember?.gender == 'Male')
            'p_father': memberId
          else
            'p_mother': memberId,
        });
        break;
      case RelationType.sibling:
        // Same reason as child above: this UPDATE creates the sibling's link to
        // the shared parents, so it must go through the RPC, not a direct write
        // the 010 policy would block. Copies whichever parents the caller has.
        final currentMember = await getFamilyMemberById(memberId);
        if (currentMember != null &&
            (currentMember.fatherId != null || currentMember.motherId != null)) {
          await client.rpc('set_member_parents', params: {
            'p_child': relatedMemberId,
            if (currentMember.fatherId != null)
              'p_father': currentMember.fatherId,
            if (currentMember.motherId != null)
              'p_mother': currentMember.motherId,
          });
        }
        break;
    }
  }

  /// Ensure two members are linked as spouses (no-op if already linked —
  /// addSpouseLink is idempotent via the unique pair constraint).
  static Future<void> _ensureSpouseLink(String idA, String idB) async {
    await addSpouseLink(idA, idB);
  }

  /// Delete a family member.
  ///
  /// Like the link/edit writes, a DELETE that RLS filters out (e.g. trying to
  /// delete someone else's claimed node) affects zero rows and returns NO
  /// error — which would look like a successful delete while the node stays in
  /// the tree. .select() the deleted rows and throw the same sentinel when none
  /// were removed, so the UI shows a real message instead of a false success.
  static Future<void> deleteFamilyMember(String id) async {
    final rows =
        await client.from('family_members').delete().eq('id', id).select('id');
    if ((rows as List).isEmpty) {
      throw Exception('vanshavali_edit_not_permitted');
    }
  }

  /// Get all family members (for offline sync).
  ///
  /// [modifiedAfter] filters on `updated_at` (migration 006), not
  /// `created_at` — `created_at` never changes after a row is inserted, so
  /// filtering on it meant incremental sync silently missed every edit made
  /// on another device (renames, relationship changes, deceased toggles):
  /// it would only ever pick up brand-new rows. `updated_at` is bumped by a
  /// DB trigger on every UPDATE, so this now actually reflects "changed
  /// since I last synced."
  static Future<List<FamilyMember>> getAllFamilyMembers({
    DateTime? modifiedAfter,
  }) async {
    var query = client.from('family_members').select();

    if (modifiedAfter != null) {
      query = query.gte('updated_at', modifiedAfter.toIso8601String());
    }

    final response = await query;
    return (response as List)
        .map((json) => FamilyMember.fromJson(json))
        .toList();
  }

  // ==================== INVITE CODES ====================

  /// Generate a random 6-character alphanumeric invite code
  static String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // Excluded I, O, 0, 1 to avoid confusion
    final rng = Random();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  /// Generate and save an invite code for a member.
  /// If the member already has a code, returns the existing one.
  static Future<String> generateInviteCode(String memberId) async {
    // Check if member already has a code
    final existing = await getFamilyMemberById(memberId);
    if (existing?.inviteCode != null) return existing!.inviteCode!;

    // Generate a unique code (retry on collision)
    for (int attempt = 0; attempt < 5; attempt++) {
      final code = _generateCode();
      try {
        await client
            .from('family_members')
            .update({'invite_code': code})
            .eq('id', memberId)
            .isFilter('auth_user_id', null); // Only set on unclaimed profiles
        return code;
      } catch (e) {
        // Unique constraint violation — retry with a new code
        if (attempt == 4) rethrow;
      }
    }
    throw Exception('Failed to generate unique invite code');
  }

  /// Look up an unclaimed member by invite code, via the
  /// `get_member_by_invite_code` RPC (migration 002).
  ///
  /// Must go through a SECURITY DEFINER RPC, not a direct table read: this
  /// is called from the invite-preview screen BEFORE the viewer has signed
  /// in (they're deciding whether to sign up), and reads now require
  /// authentication (see migration 006) — a direct table query would return
  /// nothing for a logged-out viewer. The RPC bypasses RLS/grants like the
  /// claim RPCs do, and is explicitly granted to `anon` for this reason.
  static Future<FamilyMember?> getMemberByInviteCode(String code) async {
    final response = await _t(client.rpc(
      'get_member_by_invite_code',
      params: {'code': code.toUpperCase()},
    ));

    if (response == null) return null;
    return FamilyMember.fromJson(response as Map<String, dynamic>);
  }

  /// Claim a profile using an invite code, via the `claim_profile_by_code`
  /// RPC (migration 002) — see [claimProfile]'s doc comment for why this
  /// must not be a direct table write (skips the "already has a profile"
  /// guard, enabling the same duplicate-profile bug class).
  static Future<FamilyMember?> claimProfileByCode(String code) async {
    if (currentUser == null) return null;

    final response = await _t(client.rpc(
      'claim_profile_by_code',
      params: {'code': code.toUpperCase()},
    ));

    if (response == null) return null;
    return FamilyMember.fromJson(response as Map<String, dynamic>);
  }

  /// Flag a duplicate profile for manual merge review, via the
  /// `flag_duplicate_for_merge` RPC (migration 009).
  ///
  /// Called when [claimProfile]/[claimProfileByCode] fails specifically
  /// because the calling user already has a claimed profile of their own —
  /// i.e. a relative separately created an unclaimed placeholder for the
  /// same real person. This does NOT merge or reassign any data; it only
  /// records the conflict (existing profile id + duplicate placeholder id)
  /// in `merge_requests` for the project owner to resolve manually via SQL.
  /// [duplicatePlaceholderId] is the id of the unclaimed row the caller was
  /// trying to claim.
  static Future<void> flagDuplicateForMerge(
    String duplicatePlaceholderId,
  ) async {
    await client.rpc(
      'flag_duplicate_for_merge',
      params: {'duplicate_placeholder_id': duplicatePlaceholderId},
    );
  }

  /// Whether the current user is allowed to edit [memberId], via the
  /// `can_edit_family_member` RPC (migration 010) — the single source of
  /// truth also enforced by the family_members UPDATE RLS policy. True for
  /// one's own profile, or for an unclaimed direct relative (father, mother,
  /// child, spouse, sibling); false for anyone else's claimed profile and for
  /// unrelated nodes. Used to gate the edit UI so users never see an edit
  /// affordance the backend would reject.
  static Future<bool> canEditMember(String memberId) async {
    if (currentUser == null) return false;
    final response = await client.rpc(
      'can_edit_family_member',
      params: {'target_id': memberId},
    );
    return response == true;
  }

  // ==================== DUPLICATE DETECTION / CLAIM REQUESTS ====================

  /// Finds existing rows that look like the same real person as the details a
  /// user just entered, via the `find_duplicate_candidates` RPC (migration
  /// 017). Read-only heuristic used to catch "someone already added a
  /// placeholder for me / this relative" BEFORE a duplicate row is created.
  ///
  /// [fatherName]/[motherName] come from the add-relative context (a child's
  /// anchor is a parent; a sibling shares the anchor's parents) and sharpen
  /// the score — omit them for a self-profile lookup. [excludeId] skips a row
  /// that shouldn't self-match (e.g. the member being edited).
  static Future<List<DuplicateCandidate>> findDuplicateCandidates({
    required String firstNameEn,
    required String lastNameEn,
    String? firstNameGu,
    String? lastNameGu,
    String? gender,
    DateTime? dob,
    String? village,
    String? fatherName,
    String? motherName,
    String? excludeId,
    int limit = 10,
  }) async {
    final response = await _t(client.rpc(
      'find_duplicate_candidates',
      params: {
        'p_first_name_en': firstNameEn,
        'p_last_name_en': lastNameEn,
        'p_first_name_gu': firstNameGu,
        'p_last_name_gu': lastNameGu,
        'p_gender': gender,
        'p_dob': dob?.toIso8601String().split('T').first,
        'p_village': village,
        'p_father_name': fatherName,
        'p_mother_name': motherName,
        'p_exclude_id': excludeId,
        'p_limit': limit,
      },
    ));
    if (response == null) return [];
    return (response as List)
        .map((row) => DuplicateCandidate.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Opens a claim request for an unclaimed placeholder found by matching, via
  /// the `request_claim` RPC (migration 017). The caller must have no profile
  /// yet; an eligible relative approves it later. Idempotent server-side.
  static Future<void> requestClaim(String targetProfileId) async {
    await _t(client.rpc('request_claim', params: {'target': targetProfileId}));
  }

  /// Approves a pending claim request (sets the target's auth_user_id to the
  /// requester), via the `approve_claim_request` RPC (migration 017).
  static Future<void> approveClaimRequest(String requestId) async {
    await _t(client.rpc(
      'approve_claim_request',
      params: {'request_id': requestId},
    ));
  }

  /// Rejects (dismisses) a pending claim request, via the
  /// `reject_claim_request` RPC (migration 017).
  static Future<void> rejectClaimRequest(String requestId) async {
    await _t(client.rpc(
      'reject_claim_request',
      params: {'request_id': requestId},
    ));
  }

  /// The approver inbox: pending claim requests the current user is eligible
  /// to approve (close registered relatives, migration 018), via the
  /// `pending_claim_requests` RPC.
  static Future<List<ClaimRequest>> pendingClaimRequests() async {
    if (currentUser == null) return [];
    final response = await _t(client.rpc('pending_claim_requests'));
    if (response == null) return [];
    return (response as List)
        .map((row) => ClaimRequest.fromJson(row as Map<String, dynamic>))
        .toList();
  }
}

/// A possible-duplicate match from `find_duplicate_candidates` — the existing
/// member plus the weighted [score] (0..1) and per-field [subScores].
class DuplicateCandidate {
  final FamilyMember member;
  final double score;
  final Map<String, dynamic> subScores;

  const DuplicateCandidate({
    required this.member,
    required this.score,
    required this.subScores,
  });

  factory DuplicateCandidate.fromJson(Map<String, dynamic> json) {
    return DuplicateCandidate(
      member: FamilyMember.fromJson(json['member'] as Map<String, dynamic>),
      score: (json['score'] as num).toDouble(),
      subScores: (json['sub_scores'] as Map<String, dynamic>?) ?? const {},
    );
  }
}

/// A pending claim request in the approver inbox (`pending_claim_requests`).
class ClaimRequest {
  final String requestId;
  final DateTime createdAt;
  final String requesterAuthUserId;

  /// The unclaimed placeholder the requester wants to claim.
  final FamilyMember target;

  /// Who is asking (migration 018); null if the account has no email.
  final String? requesterEmail;

  const ClaimRequest({
    required this.requestId,
    required this.createdAt,
    required this.requesterAuthUserId,
    required this.target,
    this.requesterEmail,
  });

  factory ClaimRequest.fromJson(Map<String, dynamic> json) {
    return ClaimRequest(
      requestId: json['request_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      requesterAuthUserId: json['requester'] as String,
      target: FamilyMember.fromJson(json['target'] as Map<String, dynamic>),
      requesterEmail: json['requester_email'] as String?,
    );
  }
}
