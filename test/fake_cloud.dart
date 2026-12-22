import 'package:voxel_lingo/services/auth/auth_service.dart';
import 'package:voxel_lingo/services/cloud/cloud_account.dart';

/// What's saved online, shared by every [FakeCloud] "phone" given it.
class FakeServer {
  final Map<String, String> saves = {};
  bool reachable = true;
}

class FakeCloud implements CloudAccount {
  FakeCloud(this.server, {this.picks});

  final FakeServer server;

  /// The account chosen in Google's picker, or null to back out of it.
  CloudUser? picks;

  @override
  CloudUser? current;

  void _connect() {
    if (!server.reachable) throw const AuthFailure('offline');
  }

  @override
  Future<CloudUser?> signIn() async {
    _connect();
    return picks == null ? null : current = picks;
  }

  @override
  Future<void> signOut() async => current = null;

  @override
  Future<String?> read() async {
    _connect();
    return server.saves[current!.uid];
  }

  @override
  Future<void> update(String Function(String? saved) change) async {
    _connect();
    // Twice, because a real transaction may retry.
    change(server.saves[current!.uid]);
    server.saves[current!.uid] = change(server.saves[current!.uid]);
  }

  @override
  Future<bool> delete() async {
    _connect();
    if (picks == null) return false;
    server.saves.remove(current!.uid);
    current = null;
    return true;
  }
}
