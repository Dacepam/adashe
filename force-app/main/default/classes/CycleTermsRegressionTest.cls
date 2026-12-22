@IsTest
private class CycleTermsRegressionTest {
    private static Savings_Group__c groupRecord(String frequency) {
        Savings_Group__c groupValue = new Savings_Group__c(Name='Terms test',
            Group_Type__c='Fixed Savings', Status__c='Active', Frequency__c=frequency,
            Contribution_Amount__c=1250);
        insert groupValue;
        return groupValue;
    }

    private static Savings_Cycle__c activate(Savings_Group__c groupValue, Date start, Date finish) {
        Savings_Cycle__c cycle = new Savings_Cycle__c(Name='Terms cycle', Savings_Group__c=groupValue.Id,
            Start_Date__c=start, End_Date__c=finish, Status__c='Draft');
        insert cycle;
        SavingsCycleActivationService.activateCycle(cycle.Id);
        return [SELECT Id, Status__c, Terms_Locked__c, Group_Type_Snapshot__c,
            Contribution_Frequency_Snapshot__c, Contribution_Amount_Snapshot__c,
            Start_Date__c, End_Date__c FROM Savings_Cycle__c WHERE Id=:cycle.Id];
    }

    @IsTest static void activeTermsRemainLocked() {
        Savings_Group__c groupValue = groupRecord('Weekly');
        Savings_Cycle__c cycle = activate(groupValue, Date.today(), Date.today().addDays(14));
        System.assertEquals('Weekly', cycle.Contribution_Frequency_Snapshot__c);
        System.assertEquals(1250, cycle.Contribution_Amount_Snapshot__c);
        System.assertEquals('Fixed Savings', cycle.Group_Type_Snapshot__c);
        System.assertEquals(true, cycle.Terms_Locked__c);
        System.assertEquals(false, Database.update(new Savings_Group__c(Id=groupValue.Id,
            Frequency__c='Monthly', Contribution_Amount__c=2500), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Group__c(Id=groupValue.Id,
            Group_Type__c='Rotating'), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Group__c(Id=groupValue.Id,
            Status__c='Inactive'), false).isSuccess());
        System.assertEquals(true, Database.update(new Savings_Group__c(Id=groupValue.Id,
            Admin__c=UserInfo.getUserId()), false).isSuccess(),
            'Chairman reassignment must remain allowed while a cycle is active.');
        System.assertEquals(UserInfo.getUserId(),
            [SELECT Admin__c FROM Savings_Group__c WHERE Id=:groupValue.Id].Admin__c,
            'The new chairman must be persisted.');
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            End_Date__c=Date.today().addDays(21), Change_Reason__c='Requested change'), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            Start_Date__c=Date.today().addDays(1), Change_Reason__c='Requested change'), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            Interest_Rate__c=5, Change_Reason__c='Requested change'), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            Interest_Type__c='Simple', Change_Reason__c='Requested change'), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            Interest_Period_End__c=Date.today().addDays(10), Change_Reason__c='Requested change'), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            Compounding_Periods__c=12, Change_Reason__c='Requested change'), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            Contribution_Amount_Snapshot__c=2500), false).isSuccess());
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            Terms_Locked__c=false), false).isSuccess());
        update new Savings_Group__c(Id=groupValue.Id, Description__c='Administrative description');
        update new Savings_Cycle__c(Id=cycle.Id, Name='Renamed cycle');
        Savings_Cycle__c saved = [SELECT Contribution_Frequency_Snapshot__c,
            Contribution_Amount_Snapshot__c FROM Savings_Cycle__c WHERE Id=:cycle.Id];
        System.assertEquals('Weekly', saved.Contribution_Frequency_Snapshot__c);
        System.assertEquals(1250, saved.Contribution_Amount_Snapshot__c);
    }

    @IsTest static void leapMonthAndHistoricalKeys() {
        Integer year = Date.today().year() + 1;
        while (Date.newInstance(year, 2, 28).addDays(1).month() != 2) year++;
        Date first = Date.newInstance(year, 1, 31);
        Savings_Group__c groupValue = groupRecord('Monthly');
        Savings_Cycle__c cycle = activate(groupValue, first, Date.newInstance(year, 3, 31));
        Member__c member = new Member__c(Name='Terms member');
        insert member;
        Membership__c membership = new Membership__c(Member__c=member.Id,
            Savings_Group__c=groupValue.Id, Status__c='Suspended');
        insert membership;
        List<Contribution__c> historical = new List<Contribution__c>{
            new Contribution__c(Savings_Cycle__c=cycle.Id, Membership__c=membership.Id,
                Due_Date__c=first, Amount_Due__c=1250, Amount_Paid__c=1250, Status__c='Paid'),
            new Contribution__c(Savings_Cycle__c=cycle.Id, Membership__c=membership.Id,
                Due_Date__c=Date.newInstance(year, 2, 29), Amount_Due__c=1250,
                Amount_Paid__c=0, Status__c='Pending')
        };
        insert historical;
        membership.Status__c = 'Active';
        update membership;
        System.assertEquals(0, ContributionScheduleService.generateForMemberships(new Set<Id>{membership.Id}));
        Map<Id,Contribution__c> saved = new Map<Id,Contribution__c>([
            SELECT Id, Status__c, Amount_Due__c, Amount_Paid__c, Schedule_Key__c FROM Contribution__c
            WHERE Membership__c=:membership.Id]);
        System.assertEquals(3, saved.size());
        System.assertEquals('Paid', saved.get(historical[0].Id).Status__c);
        System.assertEquals(1250, saved.get(historical[0].Id).Amount_Paid__c);
        System.assertEquals('Pending', saved.get(historical[1].Id).Status__c);
        System.assertEquals(null, saved.get(historical[1].Id).Schedule_Key__c);
        Date last = Date.newInstance(year, 3, 31);
        System.assertEquals(1, [SELECT COUNT() FROM Contribution__c WHERE Membership__c=:membership.Id
            AND Due_Date__c=:last]);
    }

    @IsTest static void draftChangesAndActivationValidation() {
        Savings_Group__c groupValue = groupRecord('Weekly');
        Savings_Cycle__c cycle = new Savings_Cycle__c(Name='Draft cycle',
            Savings_Group__c=groupValue.Id, Status__c='Draft',
            Start_Date__c=Date.today(), End_Date__c=Date.today().addDays(28));
        insert cycle;
        update new Savings_Cycle__c(Id=cycle.Id, End_Date__c=Date.today().addDays(35),
            Change_Reason__c='Correct draft duration');
        System.assertEquals(1, [SELECT COUNT() FROM Cycle_Change_Log__c
            WHERE Savings_Cycle__c=:cycle.Id AND Field_Changed__c='End_Date__c']);
        System.assertEquals(false, Database.update(new Savings_Cycle__c(Id=cycle.Id,
            Start_Date__c=Date.today().addDays(1)), false).isSuccess());
        try {
            SavingsCycleActivationService.activateCycle(null);
            System.assert(false, 'A cycle ID is required.');
        } catch (AuraHandledException expected) { }
        SavingsCycleActivationService.activateCycle(cycle.Id);
        try {
            SavingsCycleActivationService.activateCycle(cycle.Id);
            System.assert(false, 'An active cycle cannot be activated again.');
        } catch (AuraHandledException expected) { }
    }

    @IsTest static void interestDatesCannotBeExtendedDuringCycle() {
        Savings_Group__c groupValue = groupRecord('Monthly');
        Savings_Cycle__c cycle = activate(groupValue, Date.today(), Date.today().addDays(30));
        Boolean rejected = false;
        try {
            InterestPeriodExtensionService.extendInterestPeriod(cycle.Id, Date.today().addDays(40), 'Request');
        } catch (AuraHandledException expected) { rejected = true; }
        System.assert(rejected);
    }

    @IsTest static void weeklyBulkActivationAndReactivation() {
        Savings_Group__c groupValue = groupRecord('Weekly');
        Savings_Cycle__c cycle = activate(groupValue, Date.today(), Date.today().addDays(14));
        List<Member__c> members = new List<Member__c>();
        for (Integer i=0; i<60; i++) members.add(new Member__c(Name='Bulk member '+i));
        insert members;
        List<Membership__c> memberships = new List<Membership__c>();
        for (Member__c member : members) memberships.add(new Membership__c(
            Member__c=member.Id, Savings_Group__c=groupValue.Id, Status__c='Suspended'));
        insert memberships;
        for (Membership__c membership : memberships) membership.Status__c='Active';
        update memberships;
        Set<Id> ids = new Map<Id,Membership__c>(memberships).keySet();
        System.assertEquals(180, [SELECT COUNT() FROM Contribution__c WHERE Membership__c IN :ids]);
        memberships[0].Status__c='Suspended';
        update memberships[0];
        memberships[0].Status__c='Active';
        update memberships[0];
        System.assertEquals(0, ContributionScheduleService.generateForMemberships(ids));
        System.assertEquals(180, [SELECT COUNT() FROM Contribution__c WHERE Membership__c IN :ids]);
    }

    @IsTest static void draftFinancialTermsAreAudited() {
        Savings_Group__c groupValue = groupRecord('Monthly');
        Savings_Cycle__c cycle = new Savings_Cycle__c(Name='Draft terms', Savings_Group__c=groupValue.Id,
            Status__c='Draft', Start_Date__c=Date.today(), End_Date__c=Date.today().addMonths(3));
        insert cycle;
        update new Savings_Cycle__c(Id=cycle.Id, Start_Date__c=Date.today().addDays(1),
            End_Date__c=Date.today().addMonths(4), Interest_Rate__c=10, Interest_Type__c='Simple',
            Interest_Period_End__c=Date.today().addMonths(2), Change_Reason__c='Draft revision');
        System.assertEquals(5, [SELECT COUNT() FROM Cycle_Change_Log__c WHERE Savings_Cycle__c=:cycle.Id]);
        System.assertEquals(null, [SELECT Change_Reason__c FROM Savings_Cycle__c WHERE Id=:cycle.Id].Change_Reason__c);
        SavingsCycleActivationService.activateCycle(cycle.Id);
        SavingsCycleTriggerHandler.closeInProgress = true;
        try { update new Savings_Cycle__c(Id=cycle.Id, Status__c='Closed'); }
        finally { SavingsCycleTriggerHandler.closeInProgress = false; }
        SavingsCycleTriggerHandler.payoutCompletionInProgress = true;
        try { update new Savings_Cycle__c(Id=cycle.Id, Status__c='Paid Out'); }
        finally { SavingsCycleTriggerHandler.payoutCompletionInProgress = false; }
    }

    @IsTest static void interestExtensionRejectsIncompleteRequests() {
        Savings_Group__c groupValue = groupRecord('Monthly');
        Savings_Cycle__c cycle = new Savings_Cycle__c(Name='Draft interest', Savings_Group__c=groupValue.Id,
            Status__c='Draft', Start_Date__c=Date.today(), End_Date__c=Date.today().addMonths(3));
        insert cycle;
        for (Integer i=0; i<4; i++) {
            Boolean rejected=false;
            try {
                InterestPeriodExtensionService.extendInterestPeriod(i==0 ? null : cycle.Id,
                    i==1 ? null : Date.today(), i==2 ? ' ' : 'Request');
            } catch (AuraHandledException expected) { rejected=true; }
            System.assert(rejected);
        }
    }
}
