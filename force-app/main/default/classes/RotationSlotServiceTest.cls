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
            SELECT Id
            FROM Savings_Cycle__c
            WHERE Name = 'Rotation Test Cycle'
            LIMIT 1
        ].Id;
    }

    private static List<Membership__c> getMemberships() {
        return [
            SELECT Id
            FROM Membership__c
            WHERE Savings_Group__r.Name = 'Rotation Test Group'
            ORDER BY CreatedDate ASC
        ];
    }

    private static List<RotationSlotService.AssignmentInput> validAssignments() {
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

        return inputs;
    }

    @IsTest
    static void assignsOneUniqueSlotPerActiveMembership() {
        Test.startTest();
        RotationSlotService.assignSlots(
            getCycleId(),
            validAssignments()
        );
        Test.stopTest();

        System.assertEquals(
            2,
            [SELECT COUNT()
             FROM Rotation_Slot__c
             WHERE Savings_Cycle__c = :getCycleId()]
        );
    }

    @IsTest
    static void returnsActiveMemberships() {
        Test.startTest();
        List<RotationSlotService.MembershipOption> options =
            RotationSlotService.getActiveMemberships(getCycleId());
        Test.stopTest();

        System.assertEquals(2, options.size());
        System.assertNotEquals(null, options[0].membershipId);
        System.assertNotEquals(null, options[0].memberName);
        System.assertEquals(null, options[0].position);
        System.assertEquals(null, options[0].payoutDate);
    }

    @IsTest
    static void returnsExistingSlotAssignments() {
        RotationSlotService.assignSlots(
            getCycleId(),
            validAssignments()
        );

        Test.startTest();
        List<RotationSlotService.MembershipOption> options =
            RotationSlotService.getActiveMemberships(getCycleId());
        Test.stopTest();

        System.assertEquals(2, options.size());

        for (RotationSlotService.MembershipOption option : options) {
            System.assertNotEquals(null, option.position);
            System.assertNotEquals(null, option.payoutDate);
        }
    }

    @IsTest
    static void updatesExistingSlotsInsteadOfCreatingDuplicates() {
        Id cycleId = getCycleId();

        RotationSlotService.assignSlots(
            cycleId,
            validAssignments()
        );

        List<Membership__c> memberships = getMemberships();

        RotationSlotService.AssignmentInput first =
            new RotationSlotService.AssignmentInput();
        first.membershipId = memberships[0].Id;
        first.position = 2;
        first.payoutDate = Date.today().addMonths(5);

        RotationSlotService.AssignmentInput second =
            new RotationSlotService.AssignmentInput();
        second.membershipId = memberships[1].Id;
        second.position = 1;
        second.payoutDate = Date.today().addMonths(6);

        Test.startTest();
        RotationSlotService.assignSlots(
            cycleId,
            new List<RotationSlotService.AssignmentInput>{
                first, second
            }
        );
        Test.stopTest();

        System.assertEquals(
            2,
            [SELECT COUNT()
             FROM Rotation_Slot__c
             WHERE Savings_Cycle__c = :cycleId]
        );

        Rotation_Slot__c updatedSlot = [
            SELECT Position__c, Payout_Date__c
            FROM Rotation_Slot__c
            WHERE Savings_Cycle__c = :cycleId
            AND Membership__c = :memberships[0].Id
            LIMIT 1
        ];

        System.assertEquals(2, updatedSlot.Position__c);
        System.assertEquals(
            Date.today().addMonths(5),
            updatedSlot.Payout_Date__c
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
                new List<RotationSlotService.AssignmentInput>{
                    first, second
                }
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

    @IsTest
    static void rejectsNullCycleId() {
        Boolean thrown = false;

        try {
            RotationSlotService.getActiveMemberships(null);
        } catch (AuraHandledException e) {
            thrown = true;
        }

        System.assert(thrown);
    }

    @IsTest
    static void rejectsNullAndEmptyAssignments() {
        Integer rejected = 0;

        try {
            RotationSlotService.assignSlots(getCycleId(), null);
        } catch (AuraHandledException e) {
            rejected++;
        }

        try {
            RotationSlotService.assignSlots(
                getCycleId(),
                new List<RotationSlotService.AssignmentInput>()
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        System.assertEquals(2, rejected);
    }

    @IsTest
    static void rejectsNullAssignmentAndMissingMembership() {
        Integer rejected = 0;

        try {
            RotationSlotService.assignSlots(
                getCycleId(),
                new List<RotationSlotService.AssignmentInput>{ null }
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        RotationSlotService.AssignmentInput missingMembership =
            new RotationSlotService.AssignmentInput();
        missingMembership.position = 1;

        try {
            RotationSlotService.assignSlots(
                getCycleId(),
                new List<RotationSlotService.AssignmentInput>{
                    missingMembership
                }
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        System.assertEquals(2, rejected);
    }

    @IsTest
    static void rejectsMissingZeroAndNegativePositions() {
        Membership__c membership = getMemberships()[0];
        Integer rejected = 0;

        RotationSlotService.AssignmentInput missingPosition =
            new RotationSlotService.AssignmentInput();
        missingPosition.membershipId = membership.Id;

        RotationSlotService.AssignmentInput zeroPosition =
            new RotationSlotService.AssignmentInput();
        zeroPosition.membershipId = membership.Id;
        zeroPosition.position = 0;

        RotationSlotService.AssignmentInput negativePosition =
            new RotationSlotService.AssignmentInput();
        negativePosition.membershipId = membership.Id;
        negativePosition.position = -1;

        for (RotationSlotService.AssignmentInput input :
            new List<RotationSlotService.AssignmentInput>{
                missingPosition, zeroPosition, negativePosition
            }) {
            try {
                RotationSlotService.assignSlots(
                    getCycleId(),
                    new List<RotationSlotService.AssignmentInput>{ input }
                );
            } catch (AuraHandledException e) {
                rejected++;
            }
        }

        System.assertEquals(3, rejected);
    }

    @IsTest
    static void rejectsMembershipOutsideActiveGroup() {
        RotationSlotService.AssignmentInput input =
            new RotationSlotService.AssignmentInput();

        input.membershipId = UserInfo.getUserId();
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

        System.assert(thrown);
    }
}
