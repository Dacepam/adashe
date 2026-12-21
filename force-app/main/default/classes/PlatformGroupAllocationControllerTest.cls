@IsTest
private class PlatformGroupAllocationControllerTest {
    private static User makeUser(String suffix) {
        Profile profileRecord = [
            SELECT Id FROM Profile WHERE UserType = 'Standard' AND PermissionsViewAllData = false AND PermissionsModifyAllData = false ORDER BY Name LIMIT 1
        ];
        String token = suffix + '.' + System.now().getTime() + '.' +
            Crypto.getRandomInteger() + '@example.org';
        User userRecord = new User(
            Alias = suffix.left(8),
            Email = token,
            EmailEncodingKey = 'UTF-8',
            LastName = suffix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = profileRecord.Id,
            Username = token
        );
        insert userRecord;
        return userRecord;
    }

    private static void assignPermission(User userRecord, String permissionName) {
        PermissionSet permissionRecord = [
            SELECT Id FROM PermissionSet WHERE Name = :permissionName LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = userRecord.Id,
            PermissionSetId = permissionRecord.Id
        );
    }

    @IsTest
    static void superAdminAllocatesOnlyToActivePlatformAdministrators() {
        User superAdmin = makeUser('superadmin');
        User firstAdmin = makeUser('platformone');
        User secondAdmin = makeUser('platformtwo');
        User incompleteAdmin = makeUser('platformlite');
        assignPermission(superAdmin, 'Adashe_Platform_Super_Admin');
        assignPermission(incompleteAdmin, 'Adashe_Platform_Admin');
        assignPermission(firstAdmin, 'Adashe_Platform_Admin');
        assignPermission(firstAdmin, 'Adashe_Portal_Dashboard');
        assignPermission(secondAdmin, 'Adashe_Platform_Admin');
        assignPermission(secondAdmin, 'Adashe_Portal_Dashboard');

        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Allocation Acceptance Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly'
        );
        System.runAs(superAdmin) {
            insert groupRecord;
            insert new Savings_Cycle__c(
                Name = 'Allocation Active Cycle',
                Savings_Group__c = groupRecord.Id,
                Start_Date__c = Date.today(),
                End_Date__c = Date.today().addMonths(1),
                Status__c = 'Active'
            );
            List<PlatformGroupAllocationController.GroupOption> groupOptions =
                PlatformGroupAllocationController.getGroups();
            System.assertEquals(1, groupOptions.size());
            List<PlatformGroupAllocationController.AdministratorOption> adminOptions =
                PlatformGroupAllocationController.getAdministrators();
            Set<Id> administratorOptionIds = new Set<Id>();
            for (PlatformGroupAllocationController.AdministratorOption option : adminOptions) {
                administratorOptionIds.add(option.userId);
            }
            System.assert(administratorOptionIds.contains(firstAdmin.Id));
            System.assert(administratorOptionIds.contains(secondAdmin.Id));
            System.assertEquals(false, administratorOptionIds.contains(incompleteAdmin.Id),
                'Users without the portal dashboard permission set must not be assignable.');
            Boolean incompleteAssignmentDenied = false;
            try {
                PlatformGroupAllocationController.assignAdministrator(
                    groupRecord.Id, incompleteAdmin.Id
                );
            } catch (AuraHandledException expected) {
                incompleteAssignmentDenied = true;
            }
            System.assertEquals(true, incompleteAssignmentDenied);
            Test.startTest();
            PlatformGroupAllocationController.assignAdministrator(
                groupRecord.Id, firstAdmin.Id
            );
            Test.stopTest();
        }
        groupRecord = [
            SELECT Platform_Administrator__c
            FROM Savings_Group__c
            WHERE Id = :groupRecord.Id
        ];
        System.assertEquals(firstAdmin.Id, groupRecord.Platform_Administrator__c);

        System.runAs(firstAdmin) {
            GroupOperationAuthorization.requireAdministrator(groupRecord.Id);
            System.assertEquals(false, Schema.sObjectType.Wallet__c.isAccessible(),
                'A platform administrator must not receive wallet object access.');
            System.assertEquals(false, Schema.sObjectType.Ledger_Entry__c.isAccessible(),
                'A platform administrator must not receive ledger object access.');
        }

        System.runAs(superAdmin) {
            // Saving the same assignment must reconcile without duplicating shares.
            PlatformGroupAllocationController.assignAdministrator(
                groupRecord.Id, firstAdmin.Id
            );
        }
        System.assertEquals(1, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :firstAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);

        System.runAs(superAdmin) {
            PlatformGroupAllocationController.assignAdministrator(
                groupRecord.Id, secondAdmin.Id
            );
        }
        System.assertEquals(0, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :firstAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
        System.assertEquals(1, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :secondAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);

        System.runAs(firstAdmin) {
            Boolean denied = false;
            try {
                GroupOperationAuthorization.requireAdministrator(groupRecord.Id);
            } catch (AuraHandledException expected) {
                denied = true;
            }
            System.assertEquals(true, denied,
                'The previous administrator must lose group authorization after reassignment.');
        }

        System.runAs(superAdmin) {
            PlatformGroupAllocationController.assignAdministrator(
                groupRecord.Id, null
            );
        }
        System.assertEquals(null, [
            SELECT Platform_Administrator__c
            FROM Savings_Group__c WHERE Id = :groupRecord.Id
        ].Platform_Administrator__c);
        System.assertEquals(0, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
    }

    @IsTest
    static void deactivationHandlerClearsPlatformAdministratorAssignment() {
        User superAdmin = makeUser('deactsuper');
        User platformAdmin = makeUser('deactadmin');
        assignPermission(superAdmin, 'Adashe_Platform_Super_Admin');
        assignPermission(platformAdmin, 'Adashe_Platform_Admin');
        assignPermission(platformAdmin, 'Adashe_Portal_Dashboard');

        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Deactivation Reconciliation Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly'
        );
        System.runAs(superAdmin) {
            insert groupRecord;
            PlatformGroupAllocationController.assignAdministrator(
                groupRecord.Id, platformAdmin.Id
            );
        }

        Test.startTest();
        GroupAdminDeactivationHandler.clearAssignments(
            new Set<Id>{ platformAdmin.Id }
        );
        Test.stopTest();

        groupRecord = [
            SELECT Platform_Administrator__c
            FROM Savings_Group__c
            WHERE Id = :groupRecord.Id
        ];
        System.assertEquals(null, groupRecord.Platform_Administrator__c,
            'Deactivating a platform administrator must clear group assignment.');
        System.assertEquals(0, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
    }

    @IsTest
    static void ordinaryUserCannotAllocateGroups() {
        User ordinaryUser = makeUser('ordinary');
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Protected Allocation Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly'
        );
        System.runAs(ordinaryUser) {
            insert groupRecord;
            Boolean denied = false;
            try {
                PlatformGroupAllocationController.assignAdministrator(
                    groupRecord.Id, null
                );
            } catch (AuraHandledException expected) {
                denied = true;
            }
            System.assertEquals(true, denied);
        }
    }
}