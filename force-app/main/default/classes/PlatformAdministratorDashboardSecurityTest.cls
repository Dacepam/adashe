@IsTest
private class PlatformAdministratorDashboardSecurityTest {
    private static User makeUser(String suffix) {
        Profile profileRecord = [
            SELECT Id FROM Profile WHERE UserType = 'Standard' AND PermissionsViewAllData = false AND PermissionsModifyAllData = false ORDER BY Name LIMIT 1
        ];
        String token = suffix + '.' + System.now().getTime() + '.' +
            Crypto.getRandomInteger() + '@adashe.test';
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

    private static void grant(User userRecord, String permissionSetName) {
        PermissionSet permissionRecord = [
            SELECT Id FROM PermissionSet WHERE Name = :permissionSetName LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = userRecord.Id,
            PermissionSetId = permissionRecord.Id
        );
    }

    @IsTest
    static void platformAdministratorsSeeOnlyTheirAssignedGroupPortfolio() {
        User firstAdmin = makeUser('scopeadmina');
        User secondAdmin = makeUser('scopeadminb');
        for (String permissionName : new List<String>{
            'Adashe_Platform_Admin', 'Adashe_Portal_Dashboard'
        }) {
            grant(firstAdmin, permissionName);
            grant(secondAdmin, permissionName);
        }

        Savings_Group__c firstGroup = new Savings_Group__c(
            Name = 'Assigned Portfolio A',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Platform_Administrator__c = firstAdmin.Id
        );
        Savings_Group__c secondGroup = new Savings_Group__c(
            Name = 'Assigned Portfolio B',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 7000,
            Frequency__c = 'Monthly',
            Platform_Administrator__c = secondAdmin.Id
        );
        User staffOwner = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(staffOwner) {
            insert new List<Savings_Group__c>{ firstGroup, secondGroup };
        }

        System.runAs(firstAdmin) {
            ChairmanDashboardService.Overview overview =
                ChairmanDashboardService.getOverview();
            System.assertEquals(true, overview.isPlatformAdmin);
            System.assertEquals(1, overview.groupCount);
            System.assertEquals(firstGroup.Id, overview.groups[0].groupId);

            PortalDashboardController.AdminDashboard portalDashboard =
                PortalDashboardController.getAdminDashboard();
            System.assertEquals(true, portalDashboard.isPlatformAdmin);
            System.assertEquals(1, portalDashboard.groupCount);
            System.assertEquals(firstGroup.Id, portalDashboard.groups[0].groupId);

            System.assertEquals(false, Schema.sObjectType.Wallet__c.isAccessible(),
                'Platform administrator dashboard access must not expose wallets.');
            System.assertEquals(false, Schema.sObjectType.Ledger_Entry__c.isAccessible(),
                'Platform administrator dashboard access must not expose ledger entries.');

            Boolean crossGroupDenied = false;
            try {
                ChairmanDashboardService.getGroupDashboard(secondGroup.Id);
            } catch (AuraHandledException expected) {
                crossGroupDenied = true;
            }
            System.assertEquals(true, crossGroupDenied,
                'A platform administrator must not drill into another administrator group.');
        }

        System.runAs(secondAdmin) {
            ChairmanDashboardService.Overview overview =
                ChairmanDashboardService.getOverview();
            System.assertEquals(1, overview.groupCount);
            System.assertEquals(secondGroup.Id, overview.groups[0].groupId);
        }
    }

    @IsTest
    static void userWithoutDashboardPermissionCannotInvokeChairmanEndpoint() {
        User ordinaryUser = makeUser('noaccess');
        System.runAs(ordinaryUser) {
            Boolean denied = false;
            try {
                ChairmanDashboardService.getOverview();
            } catch (AuraHandledException expected) {
                denied = true;
            }
            System.assertEquals(true, denied);
        }
    }
}