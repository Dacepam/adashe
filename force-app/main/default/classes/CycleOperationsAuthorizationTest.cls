@IsTest
private class CycleOperationsAuthorizationTest {
    private class ForeignGroupContext {
        User actor;
        Id cycleId;
    }

    @TestSetup
    static void setupOwnerGroup() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Authorization Owner Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;
        insert new Savings_Cycle__c(
            Name = 'Authorization Owner Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addMonths(-2),
            End_Date__c = Date.today().addDays(-1),
            Status__c = 'Active'
        );
    }

    private static User makeUser(String suffix) {
        Profile profileRecord = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        String uniquePart = String.valueOf(DateTime.now().getTime()) + suffix;
        User actor = new User(
            Alias = ('sec' + suffix.left(5)).left(8),
            Email = 'security-' + uniquePart + '@adashe.test',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Authorization ' + suffix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = profileRecord.Id,
            Username = 'security-' + uniquePart + '@adashe.test'
        );
        insert actor;
        return actor;
    }

    private static ForeignGroupContext makeForeignGroup(String suffix, Boolean platformAdmin) {
        ForeignGroupContext context = new ForeignGroupContext();
        context.actor = makeUser(suffix);
        User actualGroupAdmin = platformAdmin ? makeUser(suffix + 'owner') : context.actor;

        if (platformAdmin) {
            PermissionSet platformPermission = [
                SELECT Id FROM PermissionSet WHERE Name = 'Adashe_Platform_Admin' LIMIT 1
            ];
            insert new PermissionSetAssignment(
                AssigneeId = context.actor.Id,
                PermissionSetId = platformPermission.Id
            );
        }

        System.runAs(context.actor) {
            Savings_Group__c foreignGroup = new Savings_Group__c(
                Name = 'Authorization Foreign Group ' + suffix,
                Group_Type__c = 'Fixed Savings',
                Status__c = 'Active',
                Contribution_Amount__c = 1000,
                Frequency__c = 'Monthly',
                Admin__c = actualGroupAdmin.Id
            );
            insert foreignGroup;
            Savings_Cycle__c foreignCycle = new Savings_Cycle__c(
                Name = 'Authorization Foreign Cycle ' + suffix,
                Savings_Group__c = foreignGroup.Id,
                Start_Date__c = Date.today().addMonths(-2),
                End_Date__c = Date.today().addDays(-1),
                Status__c = 'Active'
            );
            insert foreignCycle;
            context.cycleId = foreignCycle.Id;
        }
        return context;
    }

    private static Id ownerCycleId() {
        return [SELECT Id FROM Savings_Cycle__c
                WHERE Name = 'Authorization Owner Cycle' LIMIT 1].Id;
    }

    @IsTest
    static void ordinaryMemberIsDeniedAdministrativeCycleActions() {
        User memberUser = makeUser('member');
        Id cycleId = ownerCycleId();
        Integer denials = 0;

        System.runAs(memberUser) {
            try {
                CycleOperationsController.closeCycle(cycleId);
            } catch (AuraHandledException e) {
                denials++;
            }
            try {
                CycleOperationsController.getCycleSummary(cycleId);
            } catch (AuraHandledException e) {
                denials++;
            }
        }
        System.assertEquals(2, denials,
            'A user who is neither the group admin nor a platform admin must be denied both operations.');
    }

    @IsTest
    static void groupAdminIsDeniedAccessToAnotherGroupsCycle() {
        ForeignGroupContext foreignContext = makeForeignGroup('groupb', false);
        Id foreignCycleId = foreignContext.cycleId;
        Integer denials = 0;

        // The current test user administers the owner group, not the foreign group.
        try {
            CycleOperationsController.closeCycle(foreignCycleId);
        } catch (AuraHandledException e) {
            denials++;
        }
        try {
            CycleOperationsController.getCycleSummary(foreignCycleId);
        } catch (AuraHandledException e) {
            denials++;
        }
        System.assertEquals(2, denials,
            'A group admin must not close or report on another group\'s cycle.');
    }

    @IsTest
    static void platformAdminCanReadAnotherGroupsCycleSummary() {
        ForeignGroupContext platformContext = makeForeignGroup('platform', true);
        CycleReportingService.CycleSummary summary;
        System.runAs(platformContext.actor) {
            summary = CycleOperationsController.getCycleSummary(platformContext.cycleId);
        }
        System.assertEquals(platformContext.cycleId, summary.cycleId,
            'A user with the platform-admin custom permission must retain cross-group oversight.');
    }
}
