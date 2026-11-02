enum UserRole {
  admin,
  manager,
  worker,
  driver,
  customer,
  support,
  guest;

  bool get isStaff =>
      this == UserRole.admin ||
      this == UserRole.manager ||
      this == UserRole.worker ||
      this == UserRole.driver ||
      this == UserRole.support;

  bool get canManageInventory =>
      this == UserRole.admin || this == UserRole.manager;

  bool get isDriver => this == UserRole.driver;

  bool get isCustomer => this == UserRole.customer || this == UserRole.guest;

  bool get isSupport => this == UserRole.support;

  static UserRole fromCognitoGroups(
    Iterable<String>? groups, {
    UserRole fallback = UserRole.guest,
  }) {
    if (groups == null || groups.isEmpty) {
      return fallback;
    }
    for (final group in groups) {
      final normalized = group.trim().toLowerCase();
      if (normalized == 'admins' || normalized == 'admin') {
        return UserRole.admin;
      }
      if (normalized == 'managers' || normalized == 'manager') {
        return UserRole.manager;
      }
      if (normalized == 'workers' || normalized == 'worker') {
        return UserRole.worker;
      }
      if (normalized == 'drivers' || normalized == 'driver') {
        return UserRole.driver;
      }
      if (normalized == 'support' || normalized == 'supports') {
        return UserRole.support;
      }
      if (normalized == 'customers' || normalized == 'customer') {
        return UserRole.customer;
      }
    }
    return fallback;
  }
}
