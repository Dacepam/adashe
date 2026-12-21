@IsTest
private class CycleCloseoutServiceTest {
    private static Id cycleId() {
        return [SELECT Id FROM Savings_Cycle__c WHERE Name = 'Sprint 5 Closeout Cycle' LIMIT 1].Id;
    }

    private static List<Membership__c> memberships() {
        return [SELECT Id, Member__c FROM Membership__c
                WHERE Savings_Group__r.Name = 'Sprint 5 Closeout Group'
                ORDER BY CreatedDate];
    }

    @TestSetup
    static void setupData() {
        Set<String> requiredPermissionNames = new Set<String>{
            'Adashe_Chairman_Dashboard', 'Adashe_Portal_Dashboard'
        };
        Set<Id> requiredPermissionIds = new Set<Id>();
        for (PermissionSet permissionRecord : [
            SELECT Id FROM PermissionSet WHERE Name IN :requiredPermissionNames
        ]) requiredPermissionIds.add(permissionRecord.Id);
        Set<Id> assignedPermissionIds = new Set<Id>();
        for (PermissionSetAssignment assignment : [
            SELECT PermissionSetId FROM PermissionSetAssignment
            WHERE AssigneeId = :UserInfo.getUserId()
              AND PermissionSetId IN :requiredPermissionIds
        ]) assignedPermissionIds.add(assignment.PermissionSetId);
        List<PermissionSetAssignment> grants = new List<PermissionSetAssignment>();
        for (Id permissionId : requiredPermissionIds) {
            if (!assignedPermissionIds.contains(permissionId)) {
                grants.add(new PermissionSetAssignment(
                    AssigneeId = UserInfo.getUserId(),
                    PermissionSetId = permissionId
                ));
            }
        }
        if (!grants.isEmpty()) insert grants;

        User setupUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(setupUser) {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Sprint 5 Closeout Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Sprint 5 Closeout Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addMonths(-2),
            End_Date__c = Date.today().addDays(-1),
            Status__c = 'Active'
        );
        insert cycle;

        List<Member__c> members = new List<Member__c>{
            new Member__c(Name = 'Closeout Member One'),
            new Member__c(Name = 'Closeout Member Two')
        };
        insert members;

        List<Membership__c> joins = new List<Membership__c>();
        for (Member__c member : members) {
            joins.add(new Membership__c(
                Member__c = member.Id,
                Savings_Group__c = groupRecord.Id,
                Status__c = 'Active',
                Join_Date__c = Date.today().addMonths(-2)
            ));
        }
        insert joins;

        insert new List<Contribution__c>{
            new Contribution__c(
                Savings_Cycle__c = cycle.Id, Membership__c = joins[0].Id,
                Due_Date__c = Date.today().addDays(-5), Amount_Due__c = 1000,
                Amount_Paid__c = 1000, Paid_Date__c = Date.today().addDays(-4),
                Status__c = 'Paid'
            ),
            new Contribution__c(
                Savings_Cycle__c = cycle.Id, Membership__c = joins[1].Id,
                Due_Date__c = Date.today().addDays(-5), Amount_Due__c = 1500,
                Amount_Paid__c = 1500, Paid_Date__c = Date.today().addDays(-3),
                Status__c = 'Paid'
            )
        };        }

    }

    @IsTest
    static void closesCycleAndCreatesMemberPayouts() {
        Test.startTest();
        List<Payout__c> payouts = CycleCloseoutService.closeCycle(cycleId());
        Test.stopTest();

        System.assertEquals(2, payouts.size());
        Decimal total = 0;
        for (Payout__c payout : payouts) {
            System.assertEquals('Pending', payout.Status__c);
            System.assertEquals(payout.Principal__c, payout.Total__c);
            System.assertEquals(0, payout.Interest__c);
            total += payout.Total__c;
        }
        System.assertEquals(2500, total);
        System.assertEquals('Closed',
            [SELECT Status__c FROM Savings_Cycle__c WHERE Id = :cycleId()].Status__c);
    }

    @IsTest
    static void closeoutIsIdempotent() {
        List<Payout__c> first = CycleCloseoutService.closeCycle(cycleId());
        Test.startTest();
        List<Payout__c> second = CycleCloseoutService.closeCycle(cycleId());
        Test.stopTest();
        System.assertEquals(first.size(), second.size());
        System.assertEquals(2,
            [SELECT COUNT() FROM Payout__c WHERE Savings_Cycle__c = :cycleId()]);
    }

    @IsTest
    static void rejectsOutstandingContribution() {
        List<Membership__c> testMemberships = memberships();
        Membership__c membership = testMemberships[0];
        insert new Contribution__c(
            Savings_Cycle__c = cycleId(), Membership__c = membership.Id,
            Due_Date__c = Date.today().addDays(-2), Amount_Due__c = 1000,
            Status__c = 'Pending'
        );
        Boolean rejected = false;
        try {
            CycleCloseoutService.closeCycle(cycleId());
        } catch (AuraHandledException e) {
            rejected = true;
        }
        System.assert(rejected, 'Outstanding contribution must block closeout.');
    }

    @IsTest
    static void rejectsCycleBeforeEndDate() {
        Savings_Group__c groupRecord = [SELECT Id FROM Savings_Group__c WHERE Name = 'Sprint 5 Closeout Group' LIMIT 1];
        Savings_Cycle__c futureCycle = new Savings_Cycle__c(
            Name = 'Sprint 5 Future Cycle', Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addDays(-5), End_Date__c = Date.today().addDays(1),
            Status__c = 'Active'
        );
        insert futureCycle;
        Boolean rejected = false;
        try {
            CycleCloseoutService.closeCycle(futureCycle.Id);
        } catch (AuraHandledException e) {
            rejected = true;
        }
        System.assert(rejected, 'A future-dated cycle must not close.');
    }
}