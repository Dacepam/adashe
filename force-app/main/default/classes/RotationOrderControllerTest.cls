@IsTest
private class RotationOrderControllerTest {
    @TestSetup
    static void setupData() {
        Savings_Group__c grp = new Savings_Group__c(
            Name = 'Rotation Visibility Group',
            Group_Type__c = 'Rotating',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert grp;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Rotation Visibility Cycle',
            Savings_Group__c = grp.Id,
            Start_Date__c = Date.today(),
            End_Date__c = Date.today().addMonths(2)
        );
        insert cycle;

        Member__c memberRecord = new Member__c(
            Name = 'Rotation Visibility Member',
            User__c = UserInfo.getUserId()
        );
        insert memberRecord;

        Membership__c membership = new Membership__c(
            Member__c = memberRecord.Id,
            Savings_Group__c = grp.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert membership;

        insert new Rotation_Slot__c(
            Savings_Cycle__c = cycle.Id,
            Membership__c = membership.Id,
            Position__c = 1,
            Payout_Date__c = Date.today().addMonths(1)
        );
    }

    @IsTest
    static void memberCanViewOwnRotation() {
        Id cycleId = [
            SELECT Id FROM Savings_Cycle__c
            WHERE Name = 'Rotation Visibility Cycle' LIMIT 1
        ].Id;

        Test.startTest();
        List<RotationOrderController.RotationRow> rows =
            RotationOrderController.getMyRotation(cycleId);
        Test.stopTest();

        System.assertEquals(1, rows.size());
        System.assertEquals('Rotation Visibility Member', rows[0].memberName);
        System.assertEquals(1, rows[0].position);
    }

    @IsTest
    static void groupAdminCanViewFullRotation() {
        Id cycleId = [
            SELECT Id FROM Savings_Cycle__c
            WHERE Name = 'Rotation Visibility Cycle' LIMIT 1
        ].Id;

        Test.startTest();
        List<RotationOrderController.RotationRow> rows =
            RotationOrderController.getAdminRotation(cycleId);
        Test.stopTest();

        System.assertEquals(1, rows.size());
        System.assertEquals(1, rows[0].position);
    }
}
