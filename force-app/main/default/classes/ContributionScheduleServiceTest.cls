@IsTest
private class ContributionScheduleServiceTest {

    private static Savings_Cycle__c createCycle(
        String frequency,
        Date startDate,
        Date endDate,
        Integer activeCount,
        Integer inactiveCount
    ) {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Schedule Test Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = frequency
        );
        insert groupRecord;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Schedule Test Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = startDate,
            End_Date__c = endDate,
            Status__c = 'Draft'
        );
        insert cycle;

        List<Member__c> members = new List<Member__c>();

        for (Integer i = 0; i < activeCount + inactiveCount; i++) {
            members.add(new Member__c(Name = 'Schedule Member ' + i));
        }
        insert members;

        List<Membership__c> memberships = new List<Membership__c>();

        for (Integer i = 0; i < members.size(); i++) {
            memberships.add(new Membership__c(
                Member__c = members[i].Id,
                Savings_Group__c = groupRecord.Id,
                Status__c = i < activeCount ? 'Active' : 'Suspended',
                Join_Date__c = Date.today()
            ));
        }
        insert memberships;

        return cycle;
    }

    @IsTest
    static void testMonthlyScheduleAndIdempotency() {
        Savings_Cycle__c cycle = createCycle(
            'Monthly',
            Date.newInstance(2027, 1, 31),
            Date.newInstance(2027, 3, 31),
            1,
            1
        );

        Test.startTest();
        SavingsCycleActivationService.activateCycle(cycle.Id);
        Test.stopTest();

        List<Contribution__c> contributions = [
            SELECT Id, Due_Date__c, Amount_Due__c, Amount_Paid__c,
                   Status__c, Schedule_Key__c
            FROM Contribution__c
            WHERE Savings_Cycle__c = :cycle.Id
            ORDER BY Due_Date__c
        ];

        System.assertEquals(3, contributions.size());
        System.assertEquals(Date.newInstance(2027, 1, 31), contributions[0].Due_Date__c);
        System.assertEquals(Date.newInstance(2027, 2, 28), contributions[1].Due_Date__c);
        System.assertEquals(Date.newInstance(2027, 3, 31), contributions[2].Due_Date__c);

        for (Contribution__c contribution : contributions) {
            System.assertEquals(5000, contribution.Amount_Due__c);
            System.assertEquals(0, contribution.Amount_Paid__c);
            System.assertEquals('Pending', contribution.Status__c);
            System.assertNotEquals(null, contribution.Schedule_Key__c);
        }

        // A paid contribution must remain paid when generation is repeated.
        contributions[0].Status__c = 'Paid';
        contributions[0].Amount_Paid__c = 5000;
        contributions[0].Paid_Date__c = contributions[0].Due_Date__c;
        update contributions[0];

        Integer secondRunCount =
            ContributionScheduleService.generateForCycle(cycle.Id);

        System.assertEquals(0, secondRunCount);

        Contribution__c paidContribution = [
            SELECT Status__c, Amount_Paid__c
            FROM Contribution__c
            WHERE Id = :contributions[0].Id
        ];

        System.assertEquals('Paid', paidContribution.Status__c);
        System.assertEquals(5000, paidContribution.Amount_Paid__c);

        System.assertEquals(
            3,
            [SELECT COUNT() FROM Contribution__c WHERE Savings_Cycle__c = :cycle.Id]
        );
    }

    @IsTest
    static void testWeeklySchedule() {
        Savings_Cycle__c cycle = createCycle(
            'Weekly',
            Date.newInstance(2027, 1, 1),
            Date.newInstance(2027, 1, 15),
            1,
            0
        );

        SavingsCycleActivationService.activateCycle(cycle.Id);

        List<Contribution__c> contributions = [
            SELECT Due_Date__c
            FROM Contribution__c
            WHERE Savings_Cycle__c = :cycle.Id
            ORDER BY Due_Date__c
        ];

        System.assertEquals(3, contributions.size());
        System.assertEquals(Date.newInstance(2027, 1, 1), contributions[0].Due_Date__c);
        System.assertEquals(Date.newInstance(2027, 1, 8), contributions[1].Due_Date__c);
        System.assertEquals(Date.newInstance(2027, 1, 15), contributions[2].Due_Date__c);
    }

    @IsTest
    static void testActivationRollsBackWhenScheduleConfigurationIsInvalid() {
        Savings_Cycle__c cycle = createCycle(
            null,
            Date.newInstance(2027, 1, 1),
            Date.newInstance(2027, 1, 15),
            1,
            0
        );

        Boolean exceptionThrown = false;

        try {
            SavingsCycleActivationService.activateCycle(cycle.Id);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }

        System.assertEquals(true, exceptionThrown);

        Savings_Cycle__c unchangedCycle = [
            SELECT Status__c, Terms_Locked__c
            FROM Savings_Cycle__c
            WHERE Id = :cycle.Id
        ];

        System.assertEquals('Draft', unchangedCycle.Status__c);
        System.assertEquals(false, unchangedCycle.Terms_Locked__c);

        System.assertEquals(
            0,
            [SELECT COUNT() FROM Contribution__c WHERE Savings_Cycle__c = :cycle.Id]
        );
    }
}
