@IsTest
private class CycleOperationsControllerTest {
    private static Id cycleId() {
        return [SELECT Id FROM Savings_Cycle__c WHERE Name = 'Sprint 5 Controller Cycle' LIMIT 1].Id;
    }

    private static User makeChairman() {
        Profile p = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        String uniquePart = String.valueOf(DateTime.now().getTime()) + 'controller';
        User chairman = new User(
            Alias = 'chcontr',
            Email = 'phase4d-controller-' + uniquePart + '@adashe.test',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Phase4D Controller Chairman',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = p.Id,
            Username = 'phase4d-controller-' + uniquePart + '@adashe.test'
        );
        insert chairman;

        Set<String> names = new Set<String>{
            'Adashe_Chairman_Dashboard', 'Adashe_Portal_Dashboard'
        };
        List<PermissionSetAssignment> grants = new List<PermissionSetAssignment>();
        for (PermissionSet ps : [SELECT Id FROM PermissionSet WHERE Name IN :names]) {
            grants.add(new PermissionSetAssignment(
                AssigneeId = chairman.Id, PermissionSetId = ps.Id
            ));
        }
        System.assertEquals(2, grants.size(), 'Both required permission sets must exist.');
        insert grants;
        return chairman;
    }

    private static User chairmanUser() {
        return [
            SELECT Id FROM User
            WHERE LastName = 'Phase4D Controller Chairman'
            LIMIT 1
        ];
    }

    @TestSetup
    static void setupData() {
        User chairman = makeChairman();
        System.runAs(chairman) {
            Savings_Group__c groupRecord = new Savings_Group__c(
                Name = 'Sprint 5 Controller Group',
                Group_Type__c = 'Fixed Savings',
                Status__c = 'Active',
                Contribution_Amount__c = 1000,
                Frequency__c = 'Monthly',
                Admin__c = chairman.Id
            );
            insert groupRecord;

            Savings_Cycle__c cycle = new Savings_Cycle__c(
                Name = 'Sprint 5 Controller Cycle',
                Savings_Group__c = groupRecord.Id,
                Start_Date__c = Date.today().addMonths(-2),
                End_Date__c = Date.today().addDays(-1),
                Status__c = 'Active'
            );
            insert cycle;

            Member__c member = new Member__c(
                Name = 'Controller Test Member',
                Email__c = 'controller-test@example.com'
            );
            insert member;
            Membership__c membership = new Membership__c(
                Member__c = member.Id,
                Savings_Group__c = groupRecord.Id,
                Status__c = 'Active',
                Join_Date__c = Date.today().addMonths(-2)
            );
            insert membership;

            insert new Contribution__c(
                Savings_Cycle__c = cycle.Id,
                Membership__c = membership.Id,
                Due_Date__c = Date.today().addDays(-5),
                Amount_Due__c = 1000,
                Amount_Paid__c = 1000,
                Paid_Date__c = Date.today().addDays(-3),
                Status__c = 'Paid'
            );
        }
    }
    @IsTest
    static void groupAdminCanCloseAndReadCycleSummary() {
        System.runAs(chairmanUser()) {

        Test.startTest();
        List<Payout__c> payouts = CycleOperationsController.closeCycle(cycleId());
        CycleReportingService.CycleSummary summary =
            CycleOperationsController.getCycleSummary(cycleId());
        Test.stopTest();

        System.assertEquals(1, payouts.size());
        System.assertEquals('Closed', summary.status);
        System.assertEquals(1, summary.payoutCount);
        System.assertEquals(1000, summary.payoutsPending);

        }
    }

    @IsTest
    static void groupAdminCanSettleSinglePayout() {
        System.runAs(chairmanUser()) {

        List<Payout__c> payouts = CycleOperationsController.closeCycle(cycleId());
        Test.startTest();
        Payout__c settled = CycleOperationsController.settlePayout(payouts[0].Id);
        Test.stopTest();
        System.assertEquals('Paid', settled.Status__c);

        }
    }

    @IsTest
    static void groupAdminCanSettleAllPayouts() {
        System.runAs(chairmanUser()) {

        CycleOperationsController.closeCycle(cycleId());
        Test.startTest();
        List<Payout__c> settled = CycleOperationsController.settleAllPayouts(cycleId());
        Test.stopTest();
        System.assertEquals(1, settled.size());
        System.assertEquals('Paid', settled[0].Status__c);

        }
    }

    @IsTest
    static void groupAdminCanRetryPaidPayoutNotification() {
        System.runAs(chairmanUser()) {

        List<Payout__c> payouts = CycleOperationsController.closeCycle(cycleId());
        Payout__c paid = CycleOperationsController.settlePayout(payouts[0].Id);
        Test.startTest();
        CycleOperationsController.NotificationRetryResponse result =
            CycleOperationsController.retryPayoutNotification(paid.Id);
        Test.stopTest();
        System.assertEquals(true, [
            SELECT Notification_Sent__c FROM Payout__c WHERE Id = :paid.Id
        ].Notification_Sent__c);
        System.assertEquals(true, result.success);
        System.assertEquals('Payout notification sent successfully.', result.message);

        }
    }

    @IsTest
    static void rejectsMissingIdentifiers() {
        System.runAs(chairmanUser()) {

        Integer rejected = 0;
        try { CycleOperationsController.closeCycle(null); }
        catch (AuraHandledException e) { rejected++; }
        try { CycleOperationsController.settlePayout(null); }
        catch (AuraHandledException e) { rejected++; }
        try { CycleOperationsController.settleAllPayouts(null); }
        catch (AuraHandledException e) { rejected++; }
        try { CycleOperationsController.getCycleSummary(null); }
        catch (AuraHandledException e) { rejected++; }
        System.assertEquals(4, rejected, 'Every controller operation must reject a missing record ID.');

        }
    }
}
