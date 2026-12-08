@IsTest
private class RotationSlotServiceTest {
    @TestSetup
    static void setupData() {
        Savings_Group__c grp = new Savings_Group__c(
            Name = 'Rotation Test Group',
            Group_Type__c = 'Rotating',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert grp;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Rotation Test Cycle',
            Savings_Group__c = grp.Id,
            Start_Date__c = Date.today().addDays(1),
            End_Date__c = Date.today().addMonths(3)
        );
        insert cycle;

        List<Member__c> members = new List<Member__c>{
            new Member__c(Name = 'Rotation Member One'),
            new Member__c(Name = 'Rotation Member Two')
        };
        insert members;

        insert new List<Membership__c>{
            new Membership__c(
                Member__c = members[0].Id,
                Savings_Group__c = grp.Id,
                Status__c = 'Active',
                Join_Date__c = Date.today()
            ),
            new Membership__c(
                Member__c = members[1].Id,
                Savings_Group__c = grp.Id,
                Status__c = 'Active',
                Join_Date__c = Date.today()
            )
        };
    }

    private static Id getCycleId() {
        return [
            SELECT Id FROM Savings_Cycle__c
            WHERE Name = 'Rotation Test Cycle' LIMIT 1
        ].Id;
    }

    private static List<Membership__c> getMemberships() {
        return [
            SELECT Id FROM Membership__c
            WHERE Savings_Group__r.Name = 'Rotation Test Group'
            ORDER BY CreatedDate ASC
        ];
    }

    @IsTest
    static void assignsOneUniqueSlotPerActiveMembership() {
        List<Membership__c> memberships = getMemberships();

        List<RotationSlotService.AssignmentInput> inputs =
            new List<RotationSlotService.AssignmentInput>();

        for (Integer i = 0; i < memberships.size(); i++) {
            RotationSlotService.AssignmentInput input =
                new RotationSlotService.AssignmentInput();
            input.membershipId = memberships[i].Id;
            input.position = i + 1;
            input.payoutDate = Date.today().addMonths(i + 1);
            inputs.add(input);
        }

        Test.startTest();
        RotationSlotService.assignSlots(getCycleId(), inputs);
        Test.stopTest();

        System.assertEquals(
            2,
            [SELECT count() FROM Rotation_Slot__c
             WHERE Savings_Cycle__c = :getCycleId()]
        );
    }

    @IsTest
    static void rejectsDuplicatePositions() {
        List<Membership__c> memberships = getMemberships();

        RotationSlotService.AssignmentInput first =
            new RotationSlotService.AssignmentInput();
        first.membershipId = memberships[0].Id;
        first.position = 1;

        RotationSlotService.AssignmentInput second =
            new RotationSlotService.AssignmentInput();
        second.membershipId = memberships[1].Id;
        second.position = 1;

        Boolean thrown = false;
        try {
            RotationSlotService.assignSlots(
                getCycleId(),
                new List<RotationSlotService.AssignmentInput>{ first, second }
            );
        } catch (AuraHandledException e) {
            thrown = true;
        }

        System.assert(thrown, 'Duplicate positions should be rejected.');
    }

    @IsTest
    static void rejectsIncompleteAssignments() {
        Membership__c membership = getMemberships()[0];

        RotationSlotService.AssignmentInput input =
            new RotationSlotService.AssignmentInput();
        input.membershipId = membership.Id;
        input.position = 1;

        Boolean thrown = false;
        try {
            RotationSlotService.assignSlots(
                getCycleId(),
                new List<RotationSlotService.AssignmentInput>{ input }
            );
        } catch (AuraHandledException e) {
            thrown = true;
        }

        System.assert(thrown, 'Incomplete rotation order should be rejected.');
    }
}
