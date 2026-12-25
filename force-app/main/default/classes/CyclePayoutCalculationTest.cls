@IsTest
private class CyclePayoutCalculationTest {
    @TestSetup
    static void grantChairmanPermissions() {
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

    }

    private static List<Payout__c> closeCycleAsChairman(Id cycleId) {
        User chairman = [
            SELECT Id
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];

        List<Payout__c> payouts;

        System.runAs(chairman) {
            payouts = CycleCloseoutService.closeCycle(cycleId);
        }

        return payouts;
    }

    @IsTest
    static void rotatingPayoutUsesPaidContributionPoolForMatchingSlotDate() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Sprint 5 Rotating Calculation Group',
            Group_Type__c = 'Rotating', Status__c = 'Active',
            Contribution_Amount__c = 1000, Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;
        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Sprint 5 Rotating Calculation Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addMonths(-2),
            End_Date__c = Date.today().addDays(-1),
            Status__c = 'Active'
        );
        insert cycle;
        List<Member__c> members = new List<Member__c>{
            new Member__c(Name = 'Rotating Calculation Member One'),
            new Member__c(Name = 'Rotating Calculation Member Two')
        };
        insert members;
        List<Membership__c> joins = new List<Membership__c>();
        for (Member__c member : members) {
            joins.add(new Membership__c(
                Member__c = member.Id, Savings_Group__c = groupRecord.Id,
                Status__c = 'Active', Join_Date__c = Date.today().addMonths(-2)
            ));
        }
        insert joins;
        Date firstPeriod = Date.today().addDays(-30);
        Date secondPeriod = Date.today().addDays(-10);
        List<Contribution__c> contributions = new List<Contribution__c>();
        for (Membership__c membership : joins) {
            contributions.add(new Contribution__c(
                Savings_Cycle__c = cycle.Id, Membership__c = membership.Id,
                Due_Date__c = firstPeriod, Amount_Due__c = 1000,
                Amount_Paid__c = 1000, Paid_Date__c = firstPeriod,
                Status__c = 'Paid'
            ));
            contributions.add(new Contribution__c(
                Savings_Cycle__c = cycle.Id, Membership__c = membership.Id,
                Due_Date__c = secondPeriod, Amount_Due__c = 1000,
                Amount_Paid__c = 1000, Paid_Date__c = secondPeriod,
                Status__c = 'Paid'
            ));
        }
        insert contributions;
        insert new List<Rotation_Slot__c>{
            new Rotation_Slot__c(Savings_Cycle__c = cycle.Id, Membership__c = joins[0].Id,
                Position__c = 1, Payout_Date__c = firstPeriod),
            new Rotation_Slot__c(Savings_Cycle__c = cycle.Id, Membership__c = joins[1].Id,
                Position__c = 2, Payout_Date__c = secondPeriod)
        };

        Test.startTest();
        List<Payout__c> payouts = closeCycleAsChairman(cycle.Id);
        Test.stopTest();
        System.assertEquals(2, payouts.size());
        for (Payout__c payout : payouts) {
            System.assertEquals(2000, payout.Principal__c);
            System.assertEquals(0, payout.Interest__c);
            System.assertEquals(2000, payout.Total__c);
        }
    }

    @IsTest
    static void savingsWithInterestUsesExistingInterestCalculatorRules() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Sprint 5 Interest Calculation Group',
            Group_Type__c = 'Savings With Interest', Status__c = 'Active',
            Contribution_Amount__c = 1000, Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;
        Date interestEnd = Date.today().addDays(-15);
        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Sprint 5 Interest Calculation Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addMonths(-2),
            End_Date__c = Date.today().addDays(-1),
            Interest_Period_End__c = interestEnd,
            Interest_Rate__c = 10,
            Interest_Type__c = 'Simple',
            Status__c = 'Active'
        );
        insert cycle;
        Member__c member = new Member__c(Name = 'Interest Calculation Member');
        insert member;
        Membership__c membership = new Membership__c(
            Member__c = member.Id, Savings_Group__c = groupRecord.Id,
            Status__c = 'Active', Join_Date__c = Date.today().addMonths(-2)
        );
        insert membership;
        insert new List<Contribution__c>{
            new Contribution__c(Savings_Cycle__c = cycle.Id, Membership__c = membership.Id,
                Due_Date__c = Date.today().addDays(-20), Amount_Due__c = 1000,
                Amount_Paid__c = 1000, Paid_Date__c = Date.today().addDays(-20),
                Status__c = 'Paid'),
            new Contribution__c(Savings_Cycle__c = cycle.Id, Membership__c = membership.Id,
                Due_Date__c = Date.today().addDays(-5), Amount_Due__c = 1000,
                Amount_Paid__c = 1000, Paid_Date__c = Date.today().addDays(-5),
                Status__c = 'Paid')
        };

        Test.startTest();
        List<Payout__c> payouts = closeCycleAsChairman(cycle.Id);
        Test.stopTest();
        System.assertEquals(1, payouts.size());
        System.assertEquals(2000, payouts[0].Principal__c);
        System.assertEquals(100, payouts[0].Interest__c);
        System.assertEquals(2100, payouts[0].Total__c);
    }
}