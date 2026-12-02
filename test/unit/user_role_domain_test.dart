import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';

void main() {
  group('UserRole Domain Unit Tests', () {
    test('Maps Cognito groups accurately to UserRole values', () {
      expect(UserRole.fromCognitoGroups(['Admins']), equals(UserRole.admin));
      expect(UserRole.fromCognitoGroups(['Drivers']), equals(UserRole.driver));
      expect(UserRole.fromCognitoGroups(['Workers']), equals(UserRole.worker));
      expect(
        UserRole.fromCognitoGroups(['Customers']),
        equals(UserRole.customer),
      );
    });

    test('Falls back to UserRole.guest when groups are empty or null', () {
      expect(UserRole.fromCognitoGroups(const []), equals(UserRole.guest));
      expect(UserRole.fromCognitoGroups(null), equals(UserRole.guest));
    });

    test('Boolean getters (isStaff, canManageInventory, isDriver) behave accurately', () {
      // Admin
      expect(UserRole.admin.isStaff, isTrue);
      expect(UserRole.admin.canManageInventory, isTrue);
      expect(UserRole.admin.isDriver, isFalse);

      // Manager
      expect(UserRole.manager.isStaff, isTrue);
      expect(UserRole.manager.canManageInventory, isTrue);
      expect(UserRole.manager.isDriver, isFalse);

      // Worker
      expect(UserRole.worker.isStaff, isTrue);
      expect(UserRole.worker.canManageInventory, isFalse);
      expect(UserRole.worker.isDriver, isFalse);

      // Driver
      expect(UserRole.driver.isStaff, isTrue);
      expect(UserRole.driver.canManageInventory, isFalse);
      expect(UserRole.driver.isDriver, isTrue);

      // Customer
      expect(UserRole.customer.isStaff, isFalse);
      expect(UserRole.customer.canManageInventory, isFalse);
      expect(UserRole.customer.isDriver, isFalse);

      // Guest
      expect(UserRole.guest.isStaff, isFalse);
      expect(UserRole.guest.canManageInventory, isFalse);
      expect(UserRole.guest.isDriver, isFalse);
    });

    test('AuthRepository remembers added roles across signOut and sign-in', () async {
      const repo = AuthRepository();
      await repo.signUp(
        name: 'Oscar Owner',
        email: 'oscar.roles@quickstock.test',
        password: 'Password123!',
      );
      await repo.addRole(UserRole.admin);
      expect(
        repo.getAssignedRoles(UserRole.admin),
        containsAll([UserRole.customer, UserRole.admin]),
      );

      await repo.signOut();
      expect(await repo.getCurrentUserRole(), equals(UserRole.guest));

      await repo.restoreRolesForTesting('oscar.roles@quickstock.test');
      expect(
        repo.getAssignedRoles(UserRole.customer),
        containsAll([UserRole.customer, UserRole.admin]),
      );
      expect(await repo.getCurrentUserRole(), equals(UserRole.admin));
    });
  });
}

