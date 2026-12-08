@IsTest
private class SavingsCycleActivationServiceTest {

    @TestSetup
    static void createTestData() {
        // Create a Fixed Savings group
        Savings_Group__c fixedGroup = new Savings_Group__c(
            Name = 'Test Fixed Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly'
        );

        // Create a Rotating group
        Savings_Group__c rotatingGroup = new Savings_Group__c(
            Name = 'Test Rotating Group',
            Group_Type__c = 'Rotating',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly'
        );

        insert new List<Savings_Group__c>{ fixedGroup, rotatingGroup };

        // Create a Fixed Savings cycle
        Savings_Cycle__c fixedCycle = new Savings_Cycle__c(
            Name = 'Test Fixed Cycle',
            Savings_Group__c = fixedGroup.Id,
            Start_Date__c = Date.today().addDays(1),
            End_Date__c = Date.today().addMonths(3)
        );

        // Create a Rotating cycle
        Savings_Cycle__c rotatingCycle = new Savings_Cycle__c(
            Name = 'Test Rotating Cycle',
            Savings_Group__c = rotatingGroup.Id,
            Start_Date__c = Date.today().addDays(1),
            End_Date__c = Date.today().addMonths(3)
        );

        insert new List<Savings_Cycle__c>{ fixedCycle, rotatingCycle };

        // Create two members
        Member__c member1 = new Member__c(
            Name = 'Test Member One'
        );

        Member__c member2 = new Member__c(
            Name = 'Test Member Two'
        );

        insert new List<Member__c>{ member1, member2 };

        // Create active memberships
        Membership__c membership1 = new Membership__c(
            Member__c = member1.Id,
            Savings_Group__c = rotatingGroup.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );

        Membership__c membership2 = new Membership__c(
            Member__c = member2.Id,
            Savings_Group__c = rotatingGroup.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );

        insert new List<Membership__c>{ membership1, membership2 };

        // Assign unique rotation positions
        Rotation_Slot__c slot1 = new Rotation_Slot__c(
            Savings_Cycle__c = rotatingCycle.Id,
            Membership__c = membership1.Id,
            Position__c = 1
        );

        Rotation_Slot__c slot2 = new Rotation_Slot__c(
            Savings_Cycle__c = rotatingCycle.Id,
            Membership__c = membership2.Id,
            Position__c = 2
        );

        insert new List<Rotation_Slot__c>{ slot1, slot2 };
    }

    @IsTest
    static void testSuccessfulFixedCycleActivation() {
        Savings_Cycle__c cycle = [
            SELECT Id, Status__c, Terms_Locked__c
            FROM Savings_Cycle__c
            WHERE Name = 'Test Fixed Cycle'
            LIMIT 1
        ];

        Test.startTest();
        SavingsCycleActivationService.activateCycle(cycle.Id);
        Test.stopTest();

        cycle = [
            SELECT Status__c, Terms_Locked__c
            FROM Savings_Cycle__c
            WHERE Id = :cycle.Id
        ];

        System.assertEquals('Active', cycle.Status__c);
        System.assertEquals(true, cycle.Terms_Locked__c);
    }

    @IsTest
    static void testSuccessfulRotatingCycleActivation() {
        Savings_Cycle__c cycle = [
            SELECT Id
            FROM Savings_Cycle__c
            WHERE Name = 'Test Rotating Cycle'
            LIMIT 1
        ];

        Test.startTest();
        SavingsCycleActivationService.activateCycle(cycle.Id);
        Test.stopTest();

        cycle = [
            SELECT Status__c, Terms_Locked__c
            FROM Savings_Cycle__c
            WHERE Id = :cycle.Id
        ];

        System.assertEquals('Active', cycle.Status__c);
        System.assertEquals(true, cycle.Terms_Locked__c);
    }

    @IsTest
    static void testActivationFailsWhenCycleIsAlreadyActive() {
        Savings_Cycle__c cycle = [
            SELECT Id
            FROM Savings_Cycle__c
            WHERE Name = 'Test Fixed Cycle'
            LIMIT 1
        ];

        SavingsCycleActivationService.activateCycle(cycle.Id);

        Test.startTest();

        Boolean exceptionThrown = false;

        try {
            SavingsCycleActivationService.activateCycle(cycle.Id);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }

        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }

    @IsTest
    static void testActivationFailsWithoutRotationSlots() {
        Savings_Cycle__c cycle = [
            SELECT Id, Savings_Group__c
            FROM Savings_Cycle__c
            WHERE Name = 'Test Rotating Cycle'
            LIMIT 1
        ];

        delete [
            SELECT Id
            FROM Rotation_Slot__c
            WHERE Savings_Cycle__c = :cycle.Id
        ];

        Test.startTest();

        Boolean exceptionThrown = false;

        try {
            SavingsCycleActivationService.activateCycle(cycle.Id);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }

        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }

    @IsTest
    static void testNullCycleId() {
        Test.startTest();

        Boolean exceptionThrown = false;

        try {
            SavingsCycleActivationService.activateCycle(null);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }

        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }
        @IsTest
    static void testSuccessfulInterestCycleActivation() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Test Interest Group',
            Group_Type__c = 'Savings With Interest',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly'
        );
        insert groupRecord;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Test Interest Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addDays(1),
            End_Date__c = Date.today().addMonths(3),
            Interest_Rate__c = 10,
            Interest_Type__c = 'Simple',
            Interest_Period_End__c = Date.today().addMonths(2)
        );
        insert cycle;

        Test.startTest();
        SavingsCycleActivationService.activateCycle(cycle.Id);
        Test.stopTest();

        cycle = [
            SELECT Status__c, Terms_Locked__c
            FROM Savings_Cycle__c
            WHERE Id = :cycle.Id
        ];

        System.assertEquals('Active', cycle.Status__c);
        System.assertEquals(true, cycle.Terms_Locked__c);
    }

    @IsTest
    static void testActivationFailsWhenStartDateIsMissing() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Test Missing Date Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly'
        );
        insert groupRecord;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Test Missing Date Cycle',
            Savings_Group__c = groupRecord.Id,
            End_Date__c = Date.today().addMonths(3)
        );
        insert cycle;

        Test.startTest();

        Boolean exceptionThrown = false;

        try {
            SavingsCycleActivationService.activateCycle(cycle.Id);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }

        Test.stopTest();

        System.assertEquals(true, exceptionThrown);

        cycle = [
            SELECT Status__c, Terms_Locked__c
            FROM Savings_Cycle__c
            WHERE Id = :cycle.Id
        ];

        System.assertEquals('Draft', cycle.Status__c);
        System.assertEquals(false, cycle.Terms_Locked__c);
    }
}
