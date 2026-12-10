@IsTest
private class SavingsCycleAutomationTest {
private static Savings_Cycle__c makeCycle(String status) {
    Savings_Group__c groupRecord = new Savings_Group__c(
        Name = 'Automation Test Group',
        Group_Type__c = 'Savings With Interest',
        Status__c = 'Active',
        Contribution_Amount__c = 5000,
        Frequency__c = 'Monthly'
    );
    insert groupRecord;

    Savings_Cycle__c cycle = new Savings_Cycle__c(
        Name = 'Automation Test Cycle',
        Savings_Group__c = groupRecord.Id,
        Start_Date__c = Date.today(),
        End_Date__c = Date.today().addMonths(3),
        Interest_Period_End__c = Date.today().addMonths(1),
        Interest_Rate__c = 10,
        Interest_Type__c = 'Simple',
        Status__c = status,
        Terms_Locked__c = status != 'Draft'
    );
    insert cycle;
    return cycle;
}

@IsTest
static void validInterestPeriodExtensionCreatesAuditLog() {
    Savings_Cycle__c cycle = makeCycle('Active');
    Date oldEnd = cycle.Interest_Period_End__c;
    Date newEnd = oldEnd.addDays(15);

    Test.startTest();
    InterestPeriodExtensionService.extendInterestPeriod(
        cycle.Id,
        newEnd,
        'Additional time for contributions'
    );
    Test.stopTest();

    Savings_Cycle__c updatedCycle = [
        SELECT Interest_Period_End__c, Change_Reason__c
        FROM Savings_Cycle__c
        WHERE Id = :cycle.Id
    ];

    System.assertEquals(newEnd, updatedCycle.Interest_Period_End__c);
    System.assertEquals(null, updatedCycle.Change_Reason__c);

    List<Cycle_Change_Log__c> logs = [
        SELECT Field_Changed__c, Old_Value__c, New_Value__c,
               Changed_By__c, Reason__c
        FROM Cycle_Change_Log__c
        WHERE Savings_Cycle__c = :cycle.Id
    ];

    System.assertEquals(1, logs.size());
    System.assertEquals('Interest_Period_End__c', logs[0].Field_Changed__c);
System.assert(
    logs[0].Old_Value__c.startsWith(String.valueOf(oldEnd)),
    'The audit log should contain the original interest period end date.'
);
System.assert(
    logs[0].New_Value__c.startsWith(String.valueOf(newEnd)),
    'The audit log should contain the updated interest period end date.'
);
    System.assertEquals(UserInfo.getUserId(), logs[0].Changed_By__c);
    System.assertEquals(
        'Additional time for contributions',
        logs[0].Reason__c
    );
}

@IsTest
static void invalidInterestPeriodExtensionsAreRejected() {
    Savings_Cycle__c cycle = makeCycle('Active');
    Date currentEnd = cycle.Interest_Period_End__c;

    // Same date must be rejected.
    Boolean sameDateRejected = false;
    try {
        InterestPeriodExtensionService.extendInterestPeriod(
            cycle.Id, currentEnd, 'Testing same date'
        );
    } catch (AuraHandledException e) {
        sameDateRejected = true;
    }
    System.assert(sameDateRejected, 'Same date should be rejected.');

    // Earlier date must be rejected.
    Boolean earlierDateRejected = false;
    try {
        InterestPeriodExtensionService.extendInterestPeriod(
            cycle.Id, currentEnd.addDays(-1), 'Testing earlier date'
        );
    } catch (AuraHandledException e) {
        earlierDateRejected = true;
    }
    System.assert(earlierDateRejected, 'Earlier date should be rejected.');

    // Date beyond savings end must be rejected.
    Boolean beyondEndRejected = false;
    try {
        InterestPeriodExtensionService.extendInterestPeriod(
            cycle.Id, cycle.End_Date__c.addDays(1), 'Testing beyond end'
        );
    } catch (AuraHandledException e) {
        beyondEndRejected = true;
    }
    System.assert(beyondEndRejected, 'Date beyond savings end should be rejected.');

    // Blank reason must be rejected.
    Boolean blankReasonRejected = false;
    try {
        InterestPeriodExtensionService.extendInterestPeriod(
            cycle.Id, currentEnd.addDays(5), ' '
        );
    } catch (AuraHandledException e) {
        blankReasonRejected = true;
    }
    System.assert(blankReasonRejected, 'Blank reason should be rejected.');
}

@IsTest
static void draftTermChangesCreateAuditLogs() {
    Savings_Cycle__c cycle = makeCycle('Draft');
    cycle.Interest_Rate__c = 12;
    cycle.Change_Reason__c = 'Updated rate after group agreement';

    update cycle;

    List<Cycle_Change_Log__c> logs = [
        SELECT Field_Changed__c, Old_Value__c, New_Value__c,
               Changed_By__c, Reason__c
        FROM Cycle_Change_Log__c
        WHERE Savings_Cycle__c = :cycle.Id
    ];

    System.assertEquals(1, logs.size());
    System.assertEquals('Interest_Rate__c', logs[0].Field_Changed__c);
System.assertEquals(10, Decimal.valueOf(logs[0].Old_Value__c));
System.assertEquals(12, Decimal.valueOf(logs[0].New_Value__c));
    System.assertEquals(UserInfo.getUserId(), logs[0].Changed_By__c);
    System.assertEquals(
        'Updated rate after group agreement',
        logs[0].Reason__c
    );
}

@IsTest
static void termChangesWithoutReasonAreRejected() {
    Savings_Cycle__c cycle = makeCycle('Draft');
    cycle.Interest_Rate__c = 15;

    Boolean rejected = false;
    try {
        update cycle;
    } catch (DmlException e) {
        rejected = true;
    }

    System.assert(rejected, 'A term change without a reason should be rejected.');
}

@IsTest
static void changeLogsCannotBeUpdatedOrDeleted() {
    Savings_Cycle__c cycle = makeCycle('Draft');
    cycle.Interest_Rate__c = 12;
    cycle.Change_Reason__c = 'Testing audit protection';
    update cycle;

    Cycle_Change_Log__c logEntry = [
        SELECT Id, Reason__c
        FROM Cycle_Change_Log__c
        WHERE Savings_Cycle__c = :cycle.Id
        LIMIT 1
    ];

    logEntry.Reason__c = 'Attempted modification';

    Boolean updateRejected = false;
    try {
        update logEntry;
    } catch (DmlException e) {
        updateRejected = true;
    }
    System.assert(updateRejected, 'Change log updates should be blocked.');

    Boolean deleteRejected = false;
    try {
        delete logEntry;
    } catch (DmlException e) {
        deleteRejected = true;
    }
    System.assert(deleteRejected, 'Change log deletion should be blocked.');
}

@IsTest
static void validLifecycleTransitionsAreAllowedAndLogged() {
    Savings_Cycle__c cycle = makeCycle('Active');

    // The trigger now requires service-controlled lifecycle transitions.
    // Set the same guards used by CycleCloseoutService and PayoutSettlementService
    // so this test verifies that authorized transitions still create audit logs.
    SavingsCycleTriggerHandler.closeInProgress = true;
    try {
        cycle.Status__c = 'Closed';
        update cycle;
    } finally {
        SavingsCycleTriggerHandler.closeInProgress = false;
    }

    SavingsCycleTriggerHandler.payoutCompletionInProgress = true;
    try {
        cycle.Status__c = 'Paid Out';
        update cycle;
    } finally {
        SavingsCycleTriggerHandler.payoutCompletionInProgress = false;
    }

    Savings_Cycle__c finalCycle = [
        SELECT Status__c
        FROM Savings_Cycle__c
        WHERE Id = :cycle.Id
    ];

    System.assertEquals('Paid Out', finalCycle.Status__c);

    List<Cycle_Change_Log__c> logs = [
        SELECT Field_Changed__c, Old_Value__c, New_Value__c,
               Changed_By__c
        FROM Cycle_Change_Log__c
        WHERE Savings_Cycle__c = :cycle.Id
        AND Field_Changed__c = 'Status__c'
    ];

    System.assertEquals(2, logs.size());
    for (Cycle_Change_Log__c entry : logs) {
        System.assertEquals(UserInfo.getUserId(), entry.Changed_By__c);
    }
}

@IsTest
static void invalidLifecycleTransitionIsRejected() {
    Savings_Cycle__c cycle = makeCycle('Active');

    cycle.Status__c = 'Draft';

    Boolean rejected = false;
    try {
        update cycle;
    } catch (DmlException e) {
        rejected = true;
    }

    System.assert(rejected, 'Active to Draft should be rejected.');
}

@IsTest
static void directDraftToActiveTransitionIsRejected() {
    Savings_Cycle__c cycle = makeCycle('Draft');
    cycle.Status__c = 'Active';

    Boolean rejected = false;
    try {
        update cycle;
    } catch (DmlException e) {
        rejected = true;
    }

    System.assert(
        rejected,
        'Draft to Active must go through the activation service.'
    );
}
    @IsTest
    static void extendingInterestPeriodRecalculatesContributionEligibility() {
        Savings_Cycle__c cycle = makeCycle('Active');

        Date oldEnd = cycle.Interest_Period_End__c;
        Date newEnd = oldEnd.addDays(15);

        List<Contribution__c> contributions = new List<Contribution__c>{
            new Contribution__c(
                Savings_Cycle__c = cycle.Id,
                Due_Date__c = oldEnd.addDays(-2),
                Paid_Date__c = oldEnd.addDays(-1),
                Amount_Due__c = 5000,
                Amount_Paid__c = 5000,
                Status__c = 'Paid',
                Interest_Eligible__c = false
            ),
            new Contribution__c(
                Savings_Cycle__c = cycle.Id,
                Due_Date__c = oldEnd.addDays(5),
                Paid_Date__c = oldEnd.addDays(5),
                Amount_Due__c = 5000,
                Amount_Paid__c = 5000,
                Status__c = 'Paid',
                Interest_Eligible__c = false
            ),
            new Contribution__c(
                Savings_Cycle__c = cycle.Id,
                Due_Date__c = newEnd.addDays(1),
                Paid_Date__c = newEnd.addDays(1),
                Amount_Due__c = 5000,
                Amount_Paid__c = 5000,
                Status__c = 'Paid',
                Interest_Eligible__c = false
            )
        };

        insert contributions;

        Test.startTest();

        InterestPeriodExtensionService.extendInterestPeriod(
            cycle.Id,
            newEnd,
            'Testing contribution eligibility recalculation'
        );

        Test.stopTest();

        Map<Id, Contribution__c> updatedContributions =
            new Map<Id, Contribution__c>([
                SELECT Id, Paid_Date__c, Interest_Eligible__c
                FROM Contribution__c
                WHERE Savings_Cycle__c = :cycle.Id
            ]);

        System.assertEquals(
            true,
            updatedContributions.get(contributions[0].Id).Interest_Eligible__c,
            'A contribution paid before the original end date must remain eligible.'
        );

        System.assertEquals(
            true,
            updatedContributions.get(contributions[1].Id).Interest_Eligible__c,
            'A contribution paid between the original and extended end dates must become eligible.'
        );

        System.assertEquals(
            false,
            updatedContributions.get(contributions[2].Id).Interest_Eligible__c,
            'A contribution paid after the extended end date must remain ineligible.'
        );
    }
}