@IsTest
private class PortalDashboardControllerTest {

    @TestSetup
    static void setupData() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Portal Coverage Group',
            Group_Type__c = 'Savings With Interest',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Portal Coverage Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today(),
            End_Date__c = Date.today(),
            Interest_Period_End__c = Date.today(),
            Interest_Rate__c = 10,
            Interest_Type__c = 'Simple',
            Contribution_Frequency_Snapshot__c = 'Monthly',
            Contribution_Amount_Snapshot__c = 5000,
            Status__c = 'Active'
        );
        insert cycle;

        Member__c memberRecord = new Member__c(
            Name = 'Portal Coverage Member',
            Email__c = 'portal.member@example.test',
            User__c = UserInfo.getUserId()
        );
        insert memberRecord;

        Membership__c membership = new Membership__c(
            Member__c = memberRecord.Id,
            Savings_Group__c = groupRecord.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today(),
            Rate_Snapshot__c = 10
        );
        insert membership;

        // The Membership trigger generates the cycle's scheduled
        // Contribution. Update that generated record rather than inserting
        // a second, unscheduled Contribution into the dashboard fixture.
        Contribution__c scheduledContribution = [
            SELECT Id, Amount_Paid__c, Status__c
            FROM Contribution__c
            WHERE Savings_Cycle__c = :cycle.Id
              AND Membership__c = :membership.Id
            LIMIT 1
        ];
        scheduledContribution.Amount_Paid__c = 1000;
        update scheduledContribution;

        insert new Rotation_Slot__c(
            Savings_Cycle__c = cycle.Id,
            Membership__c = membership.Id,
            Payout_Date__c = Date.today().addDays(14),
            Position__c = 1
        );
    }

    @IsTest
    static void memberDashboardReturnsMemberActivity() {
        Test.startTest();
        PortalDashboardController.MemberDashboard result =
            PortalDashboardController.getMemberDashboard();
        Test.stopTest();

        System.assertEquals('Portal Coverage Member', result.memberName);
        System.assertEquals(1, result.groupCount);
        System.assertEquals(1, result.activeCycleCount);
        System.assertEquals(1, result.outstandingContributionCount);
        System.assertEquals(5000, result.totalDue);
        System.assertEquals(1000, result.totalPaid);
        System.assertEquals(4000, result.outstandingAmount);
        System.assertEquals(1, result.upcomingPayoutCount);
        System.assertEquals(1, result.groups.size());
        System.assertEquals(1, result.cycles.size());
        System.assertEquals(1, result.upcomingPayouts.size());
        System.assertEquals(
            'Portal Coverage Group',
            result.groups[0].groupName
        );
        System.assertEquals(
            'Portal Coverage Member',
            result.upcomingPayouts[0].memberName
        );
    }

    @IsTest
    static void adminDashboardReturnsGroupMetrics() {
        Test.startTest();
        PortalDashboardController.AdminDashboard result =
            PortalDashboardController.getAdminDashboard();
        Test.stopTest();

        System.assertEquals(true, result.isPlatformAdmin);
        System.assertEquals(1, result.groupCount);
        System.assertEquals(1, result.activeGroupCount);
        System.assertEquals(1, result.memberCount);
        System.assertEquals(1, result.activeCycleCount);
        System.assertEquals(1, result.pendingContributionCount);
        System.assertEquals(4000, result.outstandingContributionAmount);
        System.assertEquals(1, result.groups.size());
        System.assertEquals(
            'Portal Coverage Group',
            result.groups[0].groupName
        );
        System.assertEquals(1, result.groups[0].memberCount);
        System.assertEquals(1, result.groups[0].activeCycleCount);
        System.assertEquals(
            1,
            result.groups[0].pendingContributionCount
        );
    }
}
