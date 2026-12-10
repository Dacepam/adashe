public without sharing class SavingsCycleTriggerHandler {

    public static Boolean activationInProgress = false;
    public static Boolean closeInProgress = false;
    public static Boolean payoutCompletionInProgress = false;

    private static Boolean termsChanged(
        Savings_Cycle__c oldCycle,
        Savings_Cycle__c newCycle
    ) {
        return oldCycle.Interest_Rate__c != newCycle.Interest_Rate__c
            || oldCycle.Interest_Type__c != newCycle.Interest_Type__c
            || oldCycle.Start_Date__c != newCycle.Start_Date__c
            || oldCycle.End_Date__c != newCycle.End_Date__c
            || oldCycle.Interest_Period_End__c != newCycle.Interest_Period_End__c;
    }

    public static void beforeUpdate(
        List<Savings_Cycle__c> newCycles,
        Map<Id, Savings_Cycle__c> oldMap
    ) {
        for (Savings_Cycle__c cycle : newCycles) {
            Savings_Cycle__c oldCycle = oldMap.get(cycle.Id);

            if (cycle.Status__c != oldCycle.Status__c) {
                Boolean validTransition =
                    (oldCycle.Status__c == 'Draft' && cycle.Status__c == 'Active')
                    || (oldCycle.Status__c == 'Active' && cycle.Status__c == 'Closed')
                    || (oldCycle.Status__c == 'Closed' && cycle.Status__c == 'Paid Out');

                if (!validTransition) {
                    cycle.Status__c.addError(
                        'Invalid cycle status transition. Cycles must move Draft → Active → Closed → Paid Out.'
                    );
                }

                if (oldCycle.Status__c == 'Active' && cycle.Status__c == 'Closed'
                    && !closeInProgress) {
                    cycle.Status__c.addError(
                        'Use the cycle closeout service to close an Active cycle.'
                    );
                }

                if (oldCycle.Status__c == 'Closed' && cycle.Status__c == 'Paid Out'
                    && !payoutCompletionInProgress) {
                    cycle.Status__c.addError(
                        'A cycle can be marked Paid Out only after all payouts are settled.'
                    );
                }

                if (oldCycle.Status__c == 'Draft'
                    && cycle.Status__c == 'Active') {

                    if (!activationInProgress) {
                        cycle.Status__c.addError(
                            'Use the cycle activation service to activate a Draft cycle.'
                        );
                    } else {
                        cycle.Terms_Locked__c = true;
                    }
                }
            }

            if (termsChanged(oldCycle, cycle)) {
                if (String.isBlank(cycle.Change_Reason__c)) {
                    cycle.Change_Reason__c.addError(
                        'Provide a reason whenever cycle terms are changed.'
                    );
                }

                if (oldCycle.Status__c == 'Active') {
                    Boolean onlyInterestEndChanged =
                        oldCycle.Interest_Period_End__c != cycle.Interest_Period_End__c
                        && oldCycle.Interest_Rate__c == cycle.Interest_Rate__c
                        && oldCycle.Interest_Type__c == cycle.Interest_Type__c
                        && oldCycle.Start_Date__c == cycle.Start_Date__c
                        && oldCycle.End_Date__c == cycle.End_Date__c;

                    if (!onlyInterestEndChanged) {
                        cycle.addError(
                            'After activation, only the interest period end date may be extended.'
                        );
                    } else {
                        if (cycle.Interest_Period_End__c == null
                            || oldCycle.Interest_Period_End__c == null
                            || cycle.Interest_Period_End__c <= oldCycle.Interest_Period_End__c) {
                            cycle.Interest_Period_End__c.addError(
                                'The new interest period end date must be later than the current date.'
                            );
                        }

                        if (cycle.Interest_Period_End__c > cycle.End_Date__c) {
                            cycle.Interest_Period_End__c.addError(
                                'Interest Period End Date cannot be later than Savings End Date.'
                            );
                        }
                    }
                } else if (oldCycle.Status__c != 'Draft') {
                    cycle.addError(
                        'Cycle terms cannot be changed after the cycle is closed or paid out.'
                    );
                }
            }
        }
    }

    public static void afterUpdate(
        List<Savings_Cycle__c> newCycles,
        Map<Id, Savings_Cycle__c> oldMap
    ) {
        List<Cycle_Change_Log__c> logs = new List<Cycle_Change_Log__c>();
        List<Savings_Cycle__c> clearReasons = new List<Savings_Cycle__c>();
        Set<Id> extendedCycleIds = new Set<Id>();
        Map<Id, Date> newInterestEnds = new Map<Id, Date>();

        for (Savings_Cycle__c cycle : newCycles) {
            Savings_Cycle__c oldCycle = oldMap.get(cycle.Id);
            String reason = cycle.Change_Reason__c;

            if (oldCycle.Interest_Rate__c != cycle.Interest_Rate__c) {
                logs.add(makeLog(cycle.Id, 'Interest_Rate__c',
                    oldCycle.Interest_Rate__c, cycle.Interest_Rate__c, reason));
            }

            if (oldCycle.Interest_Type__c != cycle.Interest_Type__c) {
                logs.add(makeLog(cycle.Id, 'Interest_Type__c',
                    oldCycle.Interest_Type__c, cycle.Interest_Type__c, reason));
            }

            if (oldCycle.Start_Date__c != cycle.Start_Date__c) {
                logs.add(makeLog(cycle.Id, 'Start_Date__c',
                    oldCycle.Start_Date__c, cycle.Start_Date__c, reason));
            }

            if (oldCycle.End_Date__c != cycle.End_Date__c) {
                logs.add(makeLog(cycle.Id, 'End_Date__c',
                    oldCycle.End_Date__c, cycle.End_Date__c, reason));
            }

            if (oldCycle.Interest_Period_End__c != cycle.Interest_Period_End__c) {
                logs.add(makeLog(cycle.Id, 'Interest_Period_End__c',
                    oldCycle.Interest_Period_End__c,
                    cycle.Interest_Period_End__c, reason));

                extendedCycleIds.add(cycle.Id);
                newInterestEnds.put(cycle.Id, cycle.Interest_Period_End__c);
            }

            if (oldCycle.Status__c != cycle.Status__c) {
                logs.add(makeLog(cycle.Id, 'Status__c',
                    oldCycle.Status__c, cycle.Status__c,
                    'Lifecycle status transition'));
            }

            if (termsChanged(oldCycle, cycle)) {
                clearReasons.add(new Savings_Cycle__c(
                    Id = cycle.Id,
                    Change_Reason__c = null
                ));
            }
        }

        if (!logs.isEmpty()) {
            insert logs;
        }

        // Re-evaluate interest eligibility when the interest period changes.
        if (!extendedCycleIds.isEmpty()) {
            List<Contribution__c> contributions = [
                SELECT Id, Savings_Cycle__c, Paid_Date__c, Interest_Eligible__c
                FROM Contribution__c
                WHERE Savings_Cycle__c IN :extendedCycleIds
            ];

            for (Contribution__c contribution : contributions) {
                Date newEnd = newInterestEnds.get(contribution.Savings_Cycle__c);

                contribution.Interest_Eligible__c =
                    newEnd != null
                    && contribution.Paid_Date__c != null
                    && contribution.Paid_Date__c <= newEnd;
            }

            if (!contributions.isEmpty()) {
                update contributions;
            }
        }

        // Clear the reason after its audit entries have been created.
        if (!clearReasons.isEmpty()) {
            update clearReasons;
        }
    }

    private static Cycle_Change_Log__c makeLog(
        Id cycleId,
        String fieldName,
        Object oldValue,
        Object newValue,
        String reason
    ) {
        return new Cycle_Change_Log__c(
            Savings_Cycle__c = cycleId,
            Field_Changed__c = fieldName,
            Old_Value__c = oldValue == null ? null : String.valueOf(oldValue),
            New_Value__c = newValue == null ? null : String.valueOf(newValue),
            Changed_By__c = UserInfo.getUserId(),
            Reason__c = reason
        );
    }
}