@IsTest
private class CycleReportingServiceTest {
    @TestSetup
    static void setupData() {
        PermissionSet chairmanPermission = [
            SELECT Id FROM PermissionSet
            WHERE Name = 'Adashe_Chairman_Dashboard' LIMIT 1
        ];
        PermissionSet portalDashboardPermission = [
            SELECT Id FROM PermissionSet
            WHERE Name = 'Adashe_Portal_Dashboard' LIMIT 1
        ];
        Set<Id> requiredPermissionIds = new Set<Id>{
            chairmanPermission.Id, portalDashboardPermission.Id
        };
        Set<Id> assignedPermissionIds = new Set<Id>();
        for (PermissionSetAssignment assignment : [
            SELECT PermissionSetId
            FROM PermissionSetAssignment
            WHERE AssigneeId = :UserInfo.getUserId()
              AND PermissionSetId IN :requiredPermissionIds
        ]) {
            assignedPermissionIds.add(assignment.PermissionSetId);
        }
        List<PermissionSetAssignment> grants =
            new List<PermissionSetAssignment>();
        for (Id permissionId : requiredPermissionIds) {
            if (!assignedPermissionIds.contains(permissionId)) {
                grants.add(new PermissionSetAssignment(
                    AssigneeId = UserInfo.getUserId(),
                    PermissionSetId = permissionId
                ));
            }
        }
        if (!grants.isEmpty()) insert grants;
        User currentUser = [
            SELECT Id FROM User WHERE Id = :UserInfo.getUserId()
        ];
        System.runAs(currentUser) {
            Savings_Group__c groupRecord = new Savings_Group__c(
                Name = 'Sprint 5 Reporting Group',
                Group_Type__c = 'Fixed Savings',
                Status__c = 'Active',
                Contribution_Amount__c = 1000,
                Frequency__c = 'Monthly',
                Admin__c = UserInfo.getUserId()
            );
            insert groupRecord;
            Savings_Cycle__c cycle = new Savings_Cycle__c(
                Name = 'Sprint 5 Reporting Cycle',
                Savings_Group__c = groupRecord.Id,
                Start_Date__c = Date.today().addMonths(-1),
                End_Date__c = Date.today().addDays(-1),
                Status__c = 'Active'
            );
            insert cycle;
            Member__c member = new Member__c(Name = 'Reporting Member');
            insert member;
            Membership__c membership = new Membership__c(
                Member__c = member.Id,
                Savings_Group__c = groupRecord.Id,
                Status__c = 'Active',
                Join_Date__c = Date.today().addMonths(-1)
            );
            insert membership;
            insert new List<Contribution__c>{
                new Contribution__c(
                    Savings_Cycle__c = cycle.Id,
                    Membership__c = membership.Id,
                    Due_Date__c = Date.today().addDays(-5),
                    Amount_Due__c = 1000,
                    Amount_Paid__c = 1000,
                    Paid_Date__c = Date.today().addDays(-4),
                    Status__c = 'Paid'
                ),
                new Contribution__c(
                    Savings_Cycle__c = cycle.Id,
                    Membership__c = membership.Id,
                    Due_Date__c = Date.today().addDays(-2),
                    Amount_Due__c = 500,
                    Status__c = 'Pending'
                )
            };
        }
    }

    // Execute reporting calls as the test user who received the required
    // chairman and portal-dashboard permission-set assignments in setupData().
    private static CycleReportingService.CycleSummary getSummaryAsTestUser(
        Id cycleId
    ) {
        CycleReportingService.CycleSummary summary;
        User testUser = [
            SELECT Id FROM User WHERE Id = :UserInfo.getUserId()
        ];

        System.runAs(testUser) {
            summary = CycleReportingService.getCycleSummary(cycleId);
        }

        return summary;
    }

    private static ChairmanDashboardService.GroupDashboard
        getGroupDashboardAsTestUser(Id groupId) {

        ChairmanDashboardService.GroupDashboard dashboard;
        User testUser = [
            SELECT Id FROM User WHERE Id = :UserInfo.getUserId()
        ];

        System.runAs(testUser) {
            dashboard = ChairmanDashboardService.getGroupDashboard(groupId);
        }

        return dashboard;
    }

    @IsTest
    static void returnsCycleFinancialTotalsForGroupAdmin() {
        Id cycleId = [
            SELECT Id FROM Savings_Cycle__c
            WHERE Name = 'Sprint 5 Reporting Cycle' LIMIT 1
        ].Id;

        Test.startTest();
        CycleReportingService.CycleSummary summary =
            getSummaryAsTestUser(cycleId);
        Test.stopTest();

        System.assertEquals(cycleId, summary.cycleId);
        System.assertEquals(2, summary.contributionCount);
        System.assertEquals(1000, summary.contributionsPaid);
        System.assertEquals(500, summary.contributionsOutstanding);
        System.assertEquals(0, summary.payoutCount);
        System.assertEquals(0, summary.payoutsPaid);
    }

    @IsTest
    static void netsPartialPaymentsAgainstOutstandingContributions() {
        Id cycleId = [
            SELECT Id FROM Savings_Cycle__c
            WHERE Name = 'Sprint 5 Reporting Cycle' LIMIT 1
        ].Id;

        Contribution__c pendingContribution = [
            SELECT Id, Amount_Paid__c
            FROM Contribution__c
            WHERE Savings_Cycle__c = :cycleId
              AND Status__c = 'Pending'
            LIMIT 1
        ];

        pendingContribution.Amount_Paid__c = 200;
        update pendingContribution;

        CycleReportingService.CycleSummary summary =
            getSummaryAsTestUser(cycleId);

        System.assertEquals(1200, summary.contributionsPaid);
        System.assertEquals(300, summary.contributionsOutstanding);
    }

    @IsTest
    static void reversalsReduceCollectedAndRestoreOutstandingContributionTotals() {
        Id cycleId = [
            SELECT Id FROM Savings_Cycle__c
            WHERE Name = 'Sprint 5 Reporting Cycle' LIMIT 1
        ].Id;

        Contribution__c paidContribution = [
            SELECT Id, Membership__c, Amount_Due__c, Amount_Paid__c
            FROM Contribution__c
            WHERE Savings_Cycle__c = :cycleId
              AND Status__c = 'Paid'
            LIMIT 1
        ];

        Id memberId = [
            SELECT Member__c FROM Membership__c
            WHERE Id = :paidContribution.Membership__c
        ].Member__c;

        Wallet__c wallet = [
            SELECT Id FROM Wallet__c
            WHERE Member__c = :memberId LIMIT 1
        ];

        WalletLedgerService.postEntry(
            wallet.Id, 'Credit', 'Top-up', 1000,
            'CYCLE-REVERSAL-SEED-' + String.valueOf(paidContribution.Id),
            'Cycle reversal test seed'
        );

        Ledger_Entry__c originalEntry = WalletLedgerService.debitContribution(
            wallet.Id,
            1000,
            'CONTRIB-' + String.valueOf(paidContribution.Id),
            'Cycle reversal test contribution',
            paidContribution.Id
        );

        LedgerReversalService.reverseEntry(
            originalEntry.Id, 'Cycle reporting reversal test'
        );

        CycleReportingService.CycleSummary summary =
            getSummaryAsTestUser(cycleId);

        System.assertEquals(0, summary.contributionsPaid);
        System.assertEquals(1500, summary.contributionsOutstanding);
    }

    @IsTest
    static void legacyReferenceOnlyReversalReducesCycleTotals() {
        Id cycleId = [
            SELECT Id FROM Savings_Cycle__c
            WHERE Name = 'Sprint 5 Reporting Cycle' LIMIT 1
        ].Id;

        Contribution__c paidContribution = [
            SELECT Id, Membership__r.Member__c
            FROM Contribution__c
            WHERE Savings_Cycle__c = :cycleId
              AND Status__c = 'Paid'
            LIMIT 1
        ];

        Wallet__c wallet = [
            SELECT Id FROM Wallet__c
            WHERE Member__c = :paidContribution.Membership__r.Member__c
            LIMIT 1
        ];

        WalletLedgerService.credit(
            wallet.Id, 1000, 'Top-up',
            'LEGACY-CYCLE-FUND-' + String.valueOf(paidContribution.Id),
            'Legacy cycle reporting test funding'
        );

        Ledger_Entry__c legacyPayment = WalletLedgerService.debit(
            wallet.Id, 1000, 'Contribution',
            'CONTRIB-' + String.valueOf(paidContribution.Id),
            'Legacy contribution payment'
        );

        System.assertEquals(null, legacyPayment.Contribution__c);

        LedgerReversalService.reverseEntry(
            legacyPayment.Id, 'Legacy cycle reporting reversal'
        );

        CycleReportingService.CycleSummary summary =
            getSummaryAsTestUser(cycleId);

        System.assertEquals(0, summary.contributionsPaid);
        System.assertEquals(1500, summary.contributionsOutstanding);
    }

    @IsTest
    static void separatesPendingPaidFailedAndReversedPayouts() {
        Id cycleId = [
            SELECT Id FROM Savings_Cycle__c
            WHERE Name = 'Sprint 5 Reporting Cycle' LIMIT 1
        ].Id;

        Id groupId = [
            SELECT Savings_Group__c FROM Savings_Cycle__c
            WHERE Id = :cycleId
        ].Savings_Group__c;

        Id existingMembershipId = [
            SELECT Id FROM Membership__c
            WHERE Member__r.Name = 'Reporting Member'
            LIMIT 1
        ].Id;

        List<Member__c> additionalMembers = new List<Member__c>{
            new Member__c(Name = 'Payout Member Two', Email__c = 'payout-two@example.org'),
            new Member__c(Name = 'Payout Member Three', Email__c = 'payout-three@example.org'),
            new Member__c(Name = 'Payout Member Four', Email__c = 'payout-four@example.org')
        };

        insert additionalMembers;

        List<Membership__c> additionalMemberships =
            new List<Membership__c>();

        for (Member__c member : additionalMembers) {
            additionalMemberships.add(new Membership__c(
                Member__c = member.Id,
                Savings_Group__c = groupId,
                Status__c = 'Active',
                Join_Date__c = Date.today()
            ));
        }

        insert additionalMemberships;

        List<Id> membershipIds = new List<Id>{
            existingMembershipId,
            additionalMemberships[0].Id,
            additionalMemberships[1].Id,
            additionalMemberships[2].Id
        };

        insert new List<Payout__c>{
            new Payout__c(
                Savings_Cycle__c = cycleId,
                Membership__c = membershipIds[0],
                Total__c = 100,
                Payout_Key__c = 'CYCLE-REPORT-PENDING-' + String.valueOf(cycleId),
                Status__c = 'Pending'
            ),
            new Payout__c(
                Savings_Cycle__c = cycleId,
                Membership__c = membershipIds[1],
                Total__c = 200,
                Payout_Key__c = 'CYCLE-REPORT-PAID-' + String.valueOf(cycleId),
                Status__c = 'Paid'
            ),
            new Payout__c(
                Savings_Cycle__c = cycleId,
                Membership__c = membershipIds[2],
                Total__c = 50,
                Payout_Key__c = 'CYCLE-REPORT-FAILED-' + String.valueOf(cycleId),
                Status__c = 'Failed'
            ),
            new Payout__c(
                Savings_Cycle__c = cycleId,
                Membership__c = membershipIds[3],
                Total__c = 25,
                Payout_Key__c = 'CYCLE-REPORT-REVERSED-' + String.valueOf(cycleId),
                Status__c = 'Reversed'
            )
        };

        CycleReportingService.CycleSummary summary =
            getSummaryAsTestUser(cycleId);

        System.assertEquals(4, summary.payoutCount);
        System.assertEquals(100, summary.payoutsPending);
        System.assertEquals(200, summary.payoutsPaid);
        System.assertEquals(50, summary.payoutsFailed);
        System.assertEquals(25, summary.payoutsReversed);

        ChairmanDashboardService.GroupDashboard groupDashboard =
            getGroupDashboardAsTestUser(groupId);

        System.assertEquals(50, groupDashboard.financials.payoutsFailed);
    }

    @IsTest
    static void rejectsCycleOutsideAssignedGroup() {
        Savings_Group__c unassignedGroup = new Savings_Group__c(
            Name = 'Unassigned Reporting Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly'
        );

        insert unassignedGroup;

        Savings_Cycle__c unassignedCycle = new Savings_Cycle__c(
            Name = 'Unassigned Reporting Cycle',
            Savings_Group__c = unassignedGroup.Id,
            Start_Date__c = Date.today(),
            End_Date__c = Date.today().addDays(30),
            Status__c = 'Active'
        );

        insert unassignedCycle;

        Boolean denied = false;

        try {
            getSummaryAsTestUser(unassignedCycle.Id);
        } catch (AuraHandledException expected) {
            denied = true;
        }

        System.assertEquals(true, denied,
            'Cycle reporting must not bypass the group assignment boundary.');
    }

    @IsTest
    static void rejectsUnknownCycleId() {
        Boolean rejected = false;

        try {
            getSummaryAsTestUser(UserInfo.getUserId());
        } catch (AuraHandledException expected) {
            rejected = true;
        }

        System.assertEquals(true, rejected);
    }

    @IsTest
    static void rejectsNullCycleId() {
        Boolean rejected = false;

        try {
            getSummaryAsTestUser(null);
        } catch (AuraHandledException e) {
            rejected = true;
        }

        System.assert(rejected);
    }
}