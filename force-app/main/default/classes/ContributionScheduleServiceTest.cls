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
        Date firstDue = Date.newInstance(Date.today().year() + 1, 1, 31);
        Savings_Cycle__c cycle = createCycle(
            'Monthly',
            firstDue,
            firstDue.addMonths(2),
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
        System.assertEquals(firstDue, contributions[0].Due_Date__c);
        System.assertEquals(firstDue.addMonths(1), contributions[1].Due_Date__c);
        System.assertEquals(firstDue.addMonths(2), contributions[2].Due_Date__c);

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
        Date firstDue = Date.today().addDays(1);
        Savings_Cycle__c cycle = createCycle(
            'Weekly',
            firstDue,
            firstDue.addDays(14),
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
        System.assertEquals(firstDue, contributions[0].Due_Date__c);
        System.assertEquals(firstDue.addDays(7), contributions[1].Due_Date__c);
        System.assertEquals(firstDue.addDays(14), contributions[2].Due_Date__c);
    }

    @IsTest
    static void testActivationOnCycleSchedulesOnlyOnOrAfterActivation() {
        Savings_Cycle__c cycle = createCycle(
            'Weekly',
            Date.today().addDays(-3),
            Date.today().addDays(11),
            0,
            0
        );
        SavingsCycleActivationService.activateCycle(cycle.Id);
        Member__c member = new Member__c(Name='Late joiner'); insert member;
        Membership__c membership = new Membership__c(Member__c=member.Id,
            Savings_Group__c=cycle.Savings_Group__c, Status__c='Suspended', Join_Date__c=Date.newInstance(2027,1,1));
        insert membership;
        membership.Status__c='Active'; update membership;
        List<Contribution__c> actual = [SELECT Due_Date__c,Amount_Due__c,Status__c,Membership__c,Savings_Cycle__c,Schedule_Key__c
            FROM Contribution__c WHERE Membership__c=:membership.Id ORDER BY Due_Date__c];
        System.assertEquals(2, actual.size());
        System.assertEquals(Date.today().addDays(4), actual[0].Due_Date__c);
        System.assertEquals(Date.today().addDays(11), actual[1].Due_Date__c);
        System.assertEquals(5000,actual[0].Amount_Due__c);
        System.assertEquals('Pending',actual[0].Status__c);
        System.assertEquals(cycle.Id,actual[0].Savings_Cycle__c);
        System.assertEquals(String.valueOf(cycle.Id)+'|'+String.valueOf(membership.Id)+'|'+String.valueOf(actual[0].Due_Date__c),actual[0].Schedule_Key__c);
        Integer second = ContributionScheduleService.generateForMemberships(new Set<Id>{membership.Id});
        System.assertEquals(0,second);
    }

    @IsTest
    static void testUnverifiedActivationDateIsNotBackfilledByScheduler() {
        Savings_Cycle__c cycle = createCycle(
            'Monthly',
            Date.newInstance(2027, 1, 1),
            Date.newInstance(2027, 3, 1),
            0,
            0
        );

        SavingsCycleActivationService.activateCycle(cycle.Id);

        Member__c member = new Member__c(Name = 'Legacy');
        insert member;

        Membership__c membership = new Membership__c(
            Member__c = member.Id,
            Savings_Group__c = cycle.Savings_Group__c,
            Status__c = 'Active'
        );

        MembershipActivationHandler.legacyFixtureMemberIds.add(member.Id);

        try {
            insert membership;
        } finally {
            MembershipActivationHandler.legacyFixtureMemberIds.remove(member.Id);
        }

        Membership__c saved = [
            SELECT Activation_Date__c
            FROM Membership__c
            WHERE Id = :membership.Id
        ];

        System.assertEquals(null, saved.Activation_Date__c);

        Integer insertedCount =
            ContributionScheduleService.generateForMemberships(
                new Set<Id>{membership.Id}
            );

        System.assertEquals(0, insertedCount);

        System.assertEquals(
            0,
            [SELECT COUNT() FROM Contribution__c
             WHERE Membership__c = :membership.Id]
        );
    }

    @IsTest
    static void testReactivationReplacesActivationDateAndDoesNotDuplicateEarlierDueDates() {
        // Create the platform administrator used for verified backfill.
        Profile p = [
            SELECT Id
            FROM Profile
            WHERE UserType = 'Standard'
            LIMIT 1
        ];

        String uniqueUsername =
            'reactivation' + System.currentTimeMillis() + '@example.org';

        User admin = new User(
            Alias = 'reactadm',
            Email = uniqueUsername,
            EmailEncodingKey = 'UTF-8',
            LastName = 'Reactivation Admin',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            Username = uniqueUsername,
            ProfileId = p.Id
        );
        insert admin;

        PermissionSet adminPermission = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Adashe_Platform_Admin'
            LIMIT 1
        ];

        insert new PermissionSetAssignment(
            AssigneeId = admin.Id,
            PermissionSetId = adminPermission.Id
        );

        System.runAs(admin) {
            // Create an active weekly cycle before the Membership.
            Savings_Group__c groupRecord = new Savings_Group__c(
                Name = 'Reactivation Group',
                Group_Type__c = 'Fixed Savings',
                Status__c = 'Active',
                Contribution_Amount__c = 5000,
                Frequency__c = 'Weekly',
                Platform_Administrator__c = admin.Id
            );
            insert groupRecord;

            Date cycleStart = Date.today().addDays(-14);
            Date verifiedDate = Date.today().addDays(-10);

            Savings_Cycle__c cycle = new Savings_Cycle__c(
                Name = 'Reactivation Cycle',
                Savings_Group__c = groupRecord.Id,
                Start_Date__c = cycleStart,
                End_Date__c = Date.today().addDays(14),
                Status__c = 'Draft'
            );
            insert cycle;

            SavingsCycleActivationService.activateCycle(cycle.Id);

            Member__c member = new Member__c(Name = 'Reactivation Member');
            insert member;

            Membership__c membership = new Membership__c(
                Member__c = member.Id,
                Savings_Group__c = groupRecord.Id,
                Status__c = 'Active'
            );

            // This fixture represents an existing legacy Active Membership
            // whose activation date was never recorded.
            MembershipActivationHandler.legacyFixtureMemberIds.add(member.Id);
            try {
                insert membership;
            } finally {
                MembershipActivationHandler.legacyFixtureMemberIds.remove(member.Id);
            }

            System.assertEquals(
                null,
                [SELECT Activation_Date__c
                 FROM Membership__c
                 WHERE Id = :membership.Id].Activation_Date__c
            );

            // Backfill the historical activation date and generate obligations.
            MembershipActivationBackfillAction.Request request =
                new MembershipActivationBackfillAction.Request();

            request.membershipId = membership.Id;
            request.verifiedActivationDate = verifiedDate;
            request.reason = 'Verified historical activation for reactivation test';

            List<MembershipActivationBackfillAction.Result> results =
                MembershipActivationBackfillAction.backfill(
                    new List<MembershipActivationBackfillAction.Request>{
                        request
                    }
                );

            System.assertEquals(1, results.size());
            System.assertEquals(true, results[0].success);

            Membership_Activation_Audit__c originalAudit = [
                SELECT Id, Verified_Date__c, Reason__c, Administrator__c
                FROM Membership_Activation_Audit__c
                WHERE Membership__c = :membership.Id
                LIMIT 1
            ];

            System.assertEquals(verifiedDate, originalAudit.Verified_Date__c);

            Integer obligationsBeforeReactivation = [
                SELECT COUNT()
                FROM Contribution__c
                WHERE Membership__c = :membership.Id
                AND Savings_Cycle__c = :cycle.Id
            ];

            System.assertEquals(
                4,
                obligationsBeforeReactivation,
                'Historical backfill should generate the four eligible weekly obligations.'
            );

            // A new activation period must receive today's date.
            membership = [
                SELECT Id, Status__c, Activation_Date__c
                FROM Membership__c
                WHERE Id = :membership.Id
            ];

            membership.Status__c = 'Suspended';
            update membership;

            membership.Status__c = 'Active';
            update membership;

            Membership__c reactivated = [
                SELECT Activation_Date__c
                FROM Membership__c
                WHERE Id = :membership.Id
            ];

            System.assertEquals(
                Date.today(),
                reactivated.Activation_Date__c,
                'Reactivation must establish a new activation date.'
            );
            System.assertNotEquals(
                verifiedDate,
                reactivated.Activation_Date__c,
                'The new activation date must differ from the historical date.'
            );

            Integer obligationsAfterReactivation = [
                SELECT COUNT()
                FROM Contribution__c
                WHERE Membership__c = :membership.Id
                AND Savings_Cycle__c = :cycle.Id
            ];

            System.assertEquals(
                obligationsBeforeReactivation,
                obligationsAfterReactivation,
                'Reactivation must not duplicate existing scheduled obligations.'
            );

            Membership_Activation_Audit__c auditAfterReactivation = [
                SELECT Id, Verified_Date__c, Reason__c, Administrator__c
                FROM Membership_Activation_Audit__c
                WHERE Membership__c = :membership.Id
                LIMIT 1
            ];

            System.assertEquals(originalAudit.Id, auditAfterReactivation.Id);
            System.assertEquals(
                originalAudit.Verified_Date__c,
                auditAfterReactivation.Verified_Date__c
            );
            System.assertEquals(
                originalAudit.Reason__c,
                auditAfterReactivation.Reason__c
            );
            System.assertEquals(
                originalAudit.Administrator__c,
                auditAfterReactivation.Administrator__c
            );
        }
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

    @IsTest
    static void testBulkActivationScopesCyclesAndPreservesPending() {
        Date today = Date.today();
        Savings_Cycle__c weekly = createCycle('Weekly', today, today.addDays(14), 0, 0);
        Savings_Cycle__c monthly = createCycle('Monthly', today.addDays(-1), today.addDays(35), 0, 0);
        Savings_Cycle__c onDue = new Savings_Cycle__c(Name='Weekly on due',
            Savings_Group__c=weekly.Savings_Group__c, Start_Date__c=today.addDays(-7),
            End_Date__c=today.addDays(14), Status__c='Draft');
        Savings_Cycle__c afterDue = new Savings_Cycle__c(Name='Weekly after due',
            Savings_Group__c=weekly.Savings_Group__c, Start_Date__c=today.addDays(-8),
            End_Date__c=today.addDays(14), Status__c='Draft');
        Savings_Cycle__c draft = new Savings_Cycle__c(Name='Draft',
            Savings_Group__c=weekly.Savings_Group__c, Start_Date__c=today,
            End_Date__c=today.addDays(14), Status__c='Draft');
        Savings_Cycle__c closed = new Savings_Cycle__c(Name='Closed',
            Savings_Group__c=weekly.Savings_Group__c, Start_Date__c=today,
            End_Date__c=today.addDays(14), Status__c='Draft');
        Savings_Cycle__c monthlyOn = new Savings_Cycle__c(Name='Monthly on due',
            Savings_Group__c=monthly.Savings_Group__c, Start_Date__c=today,
            End_Date__c=today.addDays(10), Status__c='Draft');
        Savings_Cycle__c monthlyBefore = new Savings_Cycle__c(Name='Monthly before due',
            Savings_Group__c=monthly.Savings_Group__c, Start_Date__c=today.addDays(1),
            End_Date__c=today.addDays(10), Status__c='Draft');
        insert new List<Savings_Cycle__c>{onDue, afterDue, draft, closed, monthlyOn, monthlyBefore};
        for (Savings_Cycle__c cycle : new List<Savings_Cycle__c>{weekly, monthly, onDue, afterDue, closed, monthlyOn, monthlyBefore}) {
            SavingsCycleActivationService.activateCycle(cycle.Id);
        }
        SavingsCycleTriggerHandler.closeInProgress = true;
        try {
            closed.Status__c = 'Closed';
            update closed;
        } finally {
            SavingsCycleTriggerHandler.closeInProgress = false;
        }
        List<Member__c> people = new List<Member__c>{new Member__c(Name='Weekly member'), new Member__c(Name='Monthly member')};
        insert people;
        List<Membership__c> memberships = new List<Membership__c>{
            new Membership__c(Member__c=people[0].Id, Savings_Group__c=weekly.Savings_Group__c, Status__c='Suspended'),
            new Membership__c(Member__c=people[1].Id, Savings_Group__c=monthly.Savings_Group__c, Status__c='Suspended')
        };
        insert memberships;
        for (Membership__c membership : memberships) membership.Status__c = 'Active';
        update memberships;
        Set<Id> ids = new Map<Id,Membership__c>(memberships).keySet();
        List<Contribution__c> rows = [SELECT Id, Membership__c, Savings_Cycle__c, Due_Date__c,
            Amount_Due__c, Status__c, Schedule_Key__c FROM Contribution__c WHERE Membership__c IN :ids];
        Map<Id,Set<Date>> datesByCycle = new Map<Id,Set<Date>>();
        for (Contribution__c row : rows) {
            Boolean monthlyGroup = new Set<Id>{monthly.Id, monthlyOn.Id, monthlyBefore.Id}.contains(row.Savings_Cycle__c);
            System.assertEquals(monthlyGroup ? memberships[1].Id : memberships[0].Id, row.Membership__c);
            if (!datesByCycle.containsKey(row.Savings_Cycle__c)) datesByCycle.put(row.Savings_Cycle__c, new Set<Date>());
            System.assert(datesByCycle.get(row.Savings_Cycle__c).add(row.Due_Date__c));
            System.assertEquals('Pending', row.Status__c);
            System.assertEquals(5000, row.Amount_Due__c);
        }
        System.assertEquals(new Set<Date>{today, today.addDays(7), today.addDays(14)}, datesByCycle.get(weekly.Id));
        System.assertEquals(new Set<Date>{today, today.addDays(7), today.addDays(14)}, datesByCycle.get(onDue.Id));
        System.assertEquals(new Set<Date>{today.addDays(6), today.addDays(13)}, datesByCycle.get(afterDue.Id));
        System.assertEquals(new Set<Date>{today.addDays(-1).addMonths(1)}, datesByCycle.get(monthly.Id));
        System.assertEquals(new Set<Date>{today}, datesByCycle.get(monthlyOn.Id));
        System.assertEquals(new Set<Date>{today.addDays(1)}, datesByCycle.get(monthlyBefore.Id));
        System.assertEquals(false, datesByCycle.containsKey(draft.Id));
        System.assertEquals(false, datesByCycle.containsKey(closed.Id));
        System.assertEquals(0, ContributionScheduleService.generateForMemberships(ids));
        Map<Id,Contribution__c> unchanged = new Map<Id,Contribution__c>([
            SELECT Id, Membership__c, Savings_Cycle__c, Due_Date__c, Amount_Due__c, Status__c, Schedule_Key__c
            FROM Contribution__c WHERE Membership__c IN :ids]);
        System.assertEquals(rows.size(), unchanged.size());
        for (Contribution__c row : rows) {
            System.assertEquals(row.Amount_Due__c, unchanged.get(row.Id).Amount_Due__c);
            System.assertEquals(row.Status__c, unchanged.get(row.Id).Status__c);
            System.assertEquals(row.Schedule_Key__c, unchanged.get(row.Id).Schedule_Key__c);
        }
    }
}
