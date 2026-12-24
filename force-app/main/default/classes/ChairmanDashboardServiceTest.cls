@IsTest
private class ChairmanDashboardServiceTest {
    private static User createPortalUser(String suffix) {
        Profile profileRecord = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        String token = suffix + '.' + System.now().getTime() + '.' + Crypto.getRandomInteger();
        User result = new User(
            Alias = suffix.left(8), Email = token + '@adashe.test',
            EmailEncodingKey = 'UTF-8', LastName = suffix,
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos', ProfileId = profileRecord.Id,
            Username = token + '@adashe.test'
        );
        insert result;
        PermissionSet portalPermission = [
            SELECT Id FROM PermissionSet WHERE Name = 'Adashe_Portal_Dashboard' LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = result.Id, PermissionSetId = portalPermission.Id
        );
        return result;
    }

    @TestSetup
    static void setupDashboardData() {
        User chairman = createPortalUser('chairman');
        grantChairmanDashboard(chairman);

        // Complete setup-object DML before creating non-setup test records.
        User platformUser = createPortalUser('platform');
        grantPlatformAdmin(platformUser);

        User staffOwner = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        Member__c memberRecord = new Member__c(
            Name = 'Chairman Dashboard Member',
            OwnerId = staffOwner.Id
        );
        System.runAs(staffOwner) {
            insert memberRecord;
        }
        System.runAs(chairman) {
            Savings_Group__c groupRecord = new Savings_Group__c(
                Name = 'Chairman Dashboard Group', Group_Type__c = 'Savings With Interest',
                Status__c = 'Active', Contribution_Amount__c = 5000,
                Frequency__c = 'Monthly', Admin__c = chairman.Id,
                Platform_Administrator__c = platformUser.Id
            );
            Database.insert(groupRecord, AccessLevel.SYSTEM_MODE);
            Savings_Cycle__c cycle = new Savings_Cycle__c(
                Name = 'Chairman Dashboard Cycle', Savings_Group__c = groupRecord.Id,
                Start_Date__c = Date.today().addMonths(-1), End_Date__c = Date.today(),
                Interest_Period_End__c = Date.today(),
                Interest_Rate__c = 10, Interest_Type__c = 'Simple', Status__c = 'Active'
            );
            Database.insert(cycle, AccessLevel.SYSTEM_MODE);
            Membership__c membership = new Membership__c(
                Member__c = memberRecord.Id, Savings_Group__c = groupRecord.Id,
                Status__c = 'Active', Join_Date__c = Date.today(), Rate_Snapshot__c = 10
            );
            Database.insert(membership, AccessLevel.SYSTEM_MODE);
            List<Contribution__c> scheduledRecords = [
                SELECT Id, Due_Date__c FROM Contribution__c
                WHERE Savings_Cycle__c = :cycle.Id AND Membership__c = :membership.Id
                ORDER BY Due_Date__c
            ];
            System.assertEquals(1, scheduledRecords.size(),
                'The one-month cycle fixture must generate exactly one monthly obligation.');
            System.assertEquals(Date.today(), scheduledRecords[0].Due_Date__c,
                'The obligation must begin on the first scheduled date on or after activation.');
            Contribution__c scheduled = scheduledRecords[0];
            scheduled.Amount_Paid__c = 1000;
            scheduled.Paid_Date__c = Date.today();
            update scheduled;
        }
    }

    private static Id dashboardGroupId() {
        return [SELECT Id FROM Savings_Group__c WHERE Name = 'Chairman Dashboard Group' LIMIT 1].Id;
    }

    private static User dashboardChairman() {
        return [SELECT Id FROM User WHERE LastName = 'chairman' LIMIT 1];
    }

    private static User dashboardPlatformAdmin() {
        return [SELECT Id FROM User WHERE LastName = 'platform' LIMIT 1];
    }

    private static void grantChairmanDashboard(User userRecord) {
        PermissionSet chairmanPermission = [
            SELECT Id FROM PermissionSet
            WHERE Name = 'Adashe_Chairman_Dashboard' LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = userRecord.Id,
            PermissionSetId = chairmanPermission.Id
        );
    }

    private static void grantPlatformAdmin(User userRecord) {
        PermissionSet adminPermission = [
            SELECT Id FROM PermissionSet WHERE Name = 'Adashe_Platform_Admin' LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = userRecord.Id, PermissionSetId = adminPermission.Id
        );
    }

    @IsTest
    static void assignedChairmanReceivesScopedPortfolioAndGroupSections() {
        User chairman = dashboardChairman();
        System.runAs(chairman) {
            Test.startTest();
            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();

            ChairmanDashboardService.GroupDashboard groupDashboard =
                ChairmanDashboardService.getGroupDashboard(dashboardGroupId());
            ChairmanDashboardService.MemberPage members =
                ChairmanDashboardService.getMembers(dashboardGroupId(), 0, 25);
            ChairmanDashboardService.ContributionPage contributions =
                ChairmanDashboardService.getContributions(dashboardGroupId(), 'All', 0, 25);
            ChairmanDashboardService.PaymentPage payments =
                ChairmanDashboardService.getPayments(dashboardGroupId(), 0, 25);
            Test.stopTest();

            System.assertEquals(1, overview.groupCount);
            System.assertEquals(1, overview.memberCount);
            System.assertEquals(1, overview.activeCycleCount);
            System.assertEquals(5000, overview.totalDue);
            System.assertEquals(1000, overview.totalCollected);
            System.assertEquals(4000, overview.outstandingAmount);
            System.assertEquals(1, groupDashboard.cycles.size());
            System.assertEquals(5000, groupDashboard.financials.totalDue);
            System.assertEquals(1000, groupDashboard.financials.totalCollected);
            System.assertEquals(4000, groupDashboard.financials.outstanding);
            System.assertEquals(1, members.totalRows);
            System.assertEquals('Chairman Dashboard Member', members.rows[0].memberName);
            System.assertEquals(1, contributions.totalRows);
            System.assertEquals(4000, contributions.rows[0].outstanding);
            System.assertEquals(1, payments.totalRows);
            System.assertEquals(1000, payments.rows[0].amount);
            System.assertEquals('Contribution record', payments.rows[0].entryType);
            Decimal currentMonthCollections = 0;
            for (ChairmanDashboardService.TrendPoint point : overview.trend) {
                if (point.yearNumber == Date.today().year() &&
                    point.monthNumber == Date.today().month()) currentMonthCollections = point.collected;
            }
            System.assertEquals(1000, currentMonthCollections,
                'Trend totals must include real partial receipts recorded against pending obligations.');
        }
    }

    @IsTest
    static void unrelatedPortalUserCannotReadChairmanGroupEndpoints() {
        User unrelatedUser = createPortalUser('unrelated');
        Id groupId = dashboardGroupId();
        System.runAs(unrelatedUser) {
            Integer denials = 0;
            try { ChairmanDashboardService.getOverview(); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getGroupDashboard(groupId); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getMembers(groupId, 0, 25); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getContributions(groupId, 'All', 0, 25); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getPayments(groupId, 0, 25); }
            catch (Exception error) { denials++; }
            System.assertEquals(5, denials,
                'Ordinary portal members must be denied chairman overview and all group detail endpoints.');
        }
    }

    @IsTest
    static void chairmanOverviewAggregatesAcrossGroupsWithoutCountingMembersTwice() {
        User chairman = dashboardChairman();
        Member__c memberRecord = [
            SELECT Id FROM Member__c WHERE Name = 'Chairman Dashboard Member' LIMIT 1
        ];
        System.runAs(chairman) {
            Savings_Group__c secondGroup = new Savings_Group__c(
                Name = 'Chairman Second Group', Group_Type__c = 'Fixed Savings',
                Status__c = 'Active', Contribution_Amount__c = 2500,
                Frequency__c = 'Weekly', Admin__c = chairman.Id
            );
            insert secondGroup;
            Database.insert(new Membership__c(
                Member__c = memberRecord.Id, Savings_Group__c = secondGroup.Id,
                Status__c = 'Active', Join_Date__c = Date.today(), Rate_Snapshot__c = 0
            ), AccessLevel.SYSTEM_MODE);

            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            System.assertEquals(2, overview.groupCount);
            System.assertEquals(1, overview.memberCount,
                'The same person in two administered groups must count once in the portfolio KPI.');
        }
    }

    @IsTest
    static void chairmanWithoutGroupsGetsAnEmptyOverview() {
        User unrelatedUser = createPortalUser('nogroups');
        grantChairmanDashboard(unrelatedUser);
        System.runAs(unrelatedUser) {
            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            System.assertEquals(0, overview.groupCount);
            System.assertEquals(0, overview.memberCount);
            System.assertEquals(0, overview.totalCollected);
            System.assertEquals(12, overview.trend.size());
        }
    }

    @IsTest
    static void platformAdminCanReadOnlyGroupsAssignedToThem() {
        User platformUser = dashboardPlatformAdmin();
        Savings_Group__c assignedGroup = [
            SELECT Id
            FROM Savings_Group__c
            WHERE Name = 'Chairman Dashboard Group'
            LIMIT 1
        ];

        System.runAs(platformUser) {
            Test.startTest();
            ChairmanDashboardService.Overview overview =
                ChairmanDashboardService.getOverview();

            System.assertEquals(true, overview.isPlatformAdmin);
            System.assertEquals(1, overview.groupCount);
            System.assertEquals(assignedGroup.Id, overview.groups[0].groupId);
            System.assertEquals(
                1,
                ChairmanDashboardService.getGroupDashboard(
                    assignedGroup.Id
                ).cycles.size()
            );
            Test.stopTest();
        }
    }

    @IsTest
    static void ordinaryMemberCannotInvokeChairmanOverview() {
        User memberUser = createPortalUser('memberonly');
        System.runAs(memberUser) {
            insert new Member__c(
                Name = 'Ordinary Dashboard Member',
                User__c = memberUser.Id
            );
            Boolean denied = false;
            try {
                ChairmanDashboardService.getOverview();
            } catch (Exception error) {
                denied = true;
            }
            System.assertEquals(true, denied,
                'Member dashboard permission alone must not grant chairman reporting access.');
        }
    }

    @IsTest
    static void groupAdminReassignmentMovesChairmanMemberShare() {
        User oldChairman = dashboardChairman();
        User newChairman = createPortalUser('newchair');
        grantChairmanDashboard(newChairman);
        Id groupId = dashboardGroupId();
        Id memberId = [
            SELECT Member__c FROM Membership__c
            WHERE Savings_Group__c = :groupId AND Status__c = 'Active'
            LIMIT 1
        ].Member__c;

        System.runAs(oldChairman) {
            Savings_Group__c groupRecord = [
                SELECT Id, Admin__c FROM Savings_Group__c WHERE Id = :groupId
            ];
            groupRecord.Admin__c = newChairman.Id;
            update groupRecord;
        }

        List<Member__Share> oldShares = [
            SELECT Id FROM Member__Share
            WHERE ParentId = :memberId
              AND UserOrGroupId = :oldChairman.Id
              AND RowCause = 'Group_Chairman_Access__c'
        ];
        List<Member__Share> newShares = [
            SELECT Id, AccessLevel FROM Member__Share
            WHERE ParentId = :memberId
              AND UserOrGroupId = :newChairman.Id
              AND RowCause = 'Group_Chairman_Access__c'
        ];
        System.assertEquals(0, oldShares.size(),
            'The former chairman must lose the member share after reassignment.');
        System.assertEquals(1, newShares.size(),
            'The newly assigned chairman must receive read-only member access.');
        System.assertEquals('Read', newShares[0].AccessLevel);
    }

    @IsTest
    static void activeCycleStillLocksGroupOperationalSettings() {
        Savings_Group__c groupRecord = [
            SELECT Id, Contribution_Amount__c
            FROM Savings_Group__c
            WHERE Name = 'Chairman Dashboard Group'
            LIMIT 1
        ];
        groupRecord.Contribution_Amount__c += 1000;

        Boolean blocked = false;
        try {
            update groupRecord;
        } catch (DmlException error) {
            blocked = error.getDmlMessage(0).contains(
                'Group operational and contribution settings cannot change while a savings cycle is Active.'
            );
        }

        System.assertEquals(true, blocked,
            'Active cycles must continue to lock group contribution settings.');
    }

    @IsTest
    static void membershipTerminationRemovesChairmanMemberShare() {
        Id groupId = dashboardGroupId();
        Membership__c membership = [
            SELECT Id, Member__c, Status__c
            FROM Membership__c
            WHERE Savings_Group__c = :groupId AND Status__c = 'Active'
            LIMIT 1
        ];
        Id chairmanId = dashboardChairman().Id;
        membership.Status__c = 'Left';
        Database.update(membership, AccessLevel.SYSTEM_MODE);

        List<Member__Share> shares = [
            SELECT Id FROM Member__Share
            WHERE ParentId = :membership.Member__c
              AND UserOrGroupId = :chairmanId
              AND RowCause = 'Group_Chairman_Access__c'
        ];
        System.assertEquals(0, shares.size(),
            'A chairman must lose member read access when the membership is no longer active.');
    }

    private static Ledger_Entry__c postDashboardWalletPayment(Id contributionId, Decimal amount) {
        Contribution__c contribution = [
            SELECT Id, Membership__r.Member__c
            FROM Contribution__c WHERE Id = :contributionId
        ];
        Wallet__c wallet = [
            SELECT Id FROM Wallet__c
            WHERE Member__c = :contribution.Membership__r.Member__c
            LIMIT 1
        ];
        WalletLedgerService.credit(
            wallet.Id, amount, 'Top-up',
            'DASH-TOPUP-' + String.valueOf(contributionId),
            'Dashboard payment test funding'
        );
        return WalletLedgerService.debitContribution(
            wallet.Id, amount, 'CONTRIB-' + String.valueOf(contributionId),
            'Dashboard payment test', contributionId
        );
    }

    @IsTest
    static void paymentActivityListsLedgerPaymentAndReversalSeparately() {
        User chairman = dashboardChairman();
        Id contributionId = [
            SELECT Id FROM Contribution__c
            WHERE Savings_Cycle__r.Savings_Group__c = :dashboardGroupId()
            LIMIT 1
        ].Id;
        System.runAs(chairman) {
            Ledger_Entry__c payment = postDashboardWalletPayment(contributionId, 1000);
            Ledger_Entry__c reversal = LedgerReversalService.reverseEntry(
                payment.Id, 'Dashboard reversal test'
            );
            ChairmanDashboardService.PaymentPage page =
                ChairmanDashboardService.getPayments(dashboardGroupId(), 0, 25);
            System.assertEquals(2, page.totalRows,
                'The original ledger payment and its reversal must be separate activity rows.');
            System.assertEquals(2, page.rows.size());
            System.assertEquals(true,
                page.rows[0].ledgerEntryId == reversal.Id ||
                page.rows[1].ledgerEntryId == reversal.Id);
            System.assertEquals(true,
                page.rows[0].ledgerEntryId == payment.Id ||
                page.rows[1].ledgerEntryId == payment.Id);
            Boolean reversalShownAsNegative = false;
            for (ChairmanDashboardService.PaymentRow row : page.rows) {
                if (row.ledgerEntryId == reversal.Id) {
                    System.assertEquals(-1000, row.amount);
                    reversalShownAsNegative = true;
                }
            }
            System.assertEquals(true, reversalShownAsNegative);
            ChairmanDashboardService.Overview overview =
                ChairmanDashboardService.getOverview();
            System.assertEquals(0, overview.totalCollected,
                'A full reversal must remove the original receipt from net collections.');
            System.assertEquals(1, overview.pendingContributionCount,
                'A reversed obligation must be counted once, not once as pending and again as reversed.');
        }
    }

    @IsTest
    static void partialReversalReducesOnlyTheReversedAmount() {
        User chairman = dashboardChairman();
        Id contributionId = [
            SELECT Id FROM Contribution__c
            WHERE Savings_Cycle__r.Savings_Group__c = :dashboardGroupId()
            LIMIT 1
        ].Id;
        System.runAs(chairman) {
            Ledger_Entry__c payment = postDashboardWalletPayment(contributionId, 1000);
            WalletLedgerService.postEntry(
                payment.Wallet__c, 'Credit', 'Reversal', 400,
                'DASH-PARTIAL-REV-' + String.valueOf(contributionId),
                'Partial reversal test', payment.Id, contributionId
            );
            Id groupId = dashboardGroupId();

            Test.startTest();

            ChairmanDashboardService.Overview overview =
                ChairmanDashboardService.getOverview();
            ChairmanDashboardService.ContributionPage contributions =
                ChairmanDashboardService.getContributions(groupId, 'All', 0, 25);

            ChairmanDashboardService.GroupDashboard groupDashboard =
                ChairmanDashboardService.getGroupDashboard(groupId);

            Test.stopTest();

            System.assertEquals(600, overview.totalCollected,
                'A partial reversal must not erase the unreversed portion of a receipt.');
            System.assertEquals(4400, overview.outstandingAmount);
            System.assertEquals(1, overview.pendingContributionCount,
                'A partially reversed pending obligation must not be double-counted.');
            System.assertEquals('Partially reversed', contributions.rows[0].status);

            Decimal currentMonthCollections = 0;
            for (ChairmanDashboardService.TrendPoint point : overview.trend) {
                if (point.yearNumber == Date.today().year() &&
                    point.monthNumber == Date.today().month()) {
                    currentMonthCollections = point.collected;
                }
            }
            System.assertEquals(600, currentMonthCollections,
                'The collection trend must net the partial reversal in its posting month.');

            System.assertEquals(600, groupDashboard.financials.totalCollected);
        }
    }

    @IsTest
    static void chairmanCannotReadAnotherChairmansGroup() {
        User otherChairman = createPortalUser('otherchair');
        grantChairmanDashboard(otherChairman);
        Id otherGroupId;
        System.runAs(otherChairman) {
            Savings_Group__c otherGroup = new Savings_Group__c(
                Name = 'Other Chairman Group',
                Group_Type__c = 'Fixed Savings',
                Status__c = 'Active',
                Contribution_Amount__c = 2000,
                Frequency__c = 'Monthly',
                Admin__c = otherChairman.Id
            );
            insert otherGroup;
            otherGroupId = otherGroup.Id;
        }

        System.runAs(dashboardChairman()) {
            Boolean denied = false;
            try {
                ChairmanDashboardService.getGroupDashboard(otherGroupId);
            } catch (Exception error) {
                denied = true;
            }
            System.assertEquals(true, denied,
                'A chairman must not read another chairman group by changing the requested group ID.');
        }
    }

    @IsTest
    static void partialPaymentsWithoutPaidDateRemainVisible() {
        User chairman = dashboardChairman();
        Id contributionId = [
            SELECT Id FROM Contribution__c
            WHERE Savings_Cycle__r.Savings_Group__c = :dashboardGroupId()
            LIMIT 1
        ].Id;
        System.runAs(chairman) {
            Contribution__c contribution = [
                SELECT Id, Paid_Date__c
                FROM Contribution__c
                WHERE Id = :contributionId
            ];
            contribution.Paid_Date__c = null;
            update contribution;

            ChairmanDashboardService.Overview overview =
                ChairmanDashboardService.getOverview();
            ChairmanDashboardService.ContributionPage contributionPage =
                ChairmanDashboardService.getContributions(
                    dashboardGroupId(), 'All', 0, 25
                );
            ChairmanDashboardService.PaymentPage paymentPage =
                ChairmanDashboardService.getPayments(dashboardGroupId(), 0, 25);

            System.assertEquals(1000, overview.totalCollected);
            System.assertEquals(4000, overview.outstandingAmount);
            System.assertEquals(1000, contributionPage.rows[0].amountPaid);
            System.assertEquals(1, paymentPage.totalRows);
            System.assertEquals(1000, paymentPage.rows[0].amount);
        }
    }

    @IsTest
    static void reversalIsRecordedAsNegativeCashFlowInItsPostingMonth() {
        User chairman = dashboardChairman();
        Id contributionId = [
            SELECT Id FROM Contribution__c
            WHERE Savings_Cycle__r.Savings_Group__c = :dashboardGroupId()
            LIMIT 1
        ].Id;
        System.runAs(chairman) {
            Contribution__c contribution = [
                SELECT Id, Paid_Date__c
                FROM Contribution__c
                WHERE Id = :contributionId
            ];
            contribution.Paid_Date__c = Date.today().addMonths(-1);
            update contribution;

            Ledger_Entry__c payment =
                postDashboardWalletPayment(contributionId, 1000);
            LedgerReversalService.reverseEntry(
                payment.Id, 'Cross-month reversal trend test'
            );

            ChairmanDashboardService.Overview overview =
                ChairmanDashboardService.getOverview();
            Decimal priorMonthCollections = 0;
            Decimal currentMonthCollections = 0;
            Date priorMonth = Date.today().addMonths(-1);
            for (ChairmanDashboardService.TrendPoint point : overview.trend) {
                if (point.yearNumber == priorMonth.year() &&
                    point.monthNumber == priorMonth.month()) {
                    priorMonthCollections = point.collected;
                }
                if (point.yearNumber == Date.today().year() &&
                    point.monthNumber == Date.today().month()) {
                    currentMonthCollections = point.collected;
                }
            }
            System.assertEquals(1000, priorMonthCollections);
            System.assertEquals(-1000, currentMonthCollections,
                'A reversal must be represented as negative cash flow in its posting month.');
        }
    }

    @IsTest
    static void legacyContributionDetailResolvesReversalByReference() {
        User chairman = dashboardChairman();
        Id contributionId = [
            SELECT Id FROM Contribution__c
            WHERE Savings_Cycle__r.Savings_Group__c = :dashboardGroupId()
            LIMIT 1
        ].Id;
        System.runAs(chairman) {
            Contribution__c contribution = [
                SELECT Id, Membership__r.Member__c
                FROM Contribution__c WHERE Id = :contributionId
            ];
            Wallet__c wallet = [
                SELECT Id FROM Wallet__c
                WHERE Member__c = :contribution.Membership__r.Member__c
                LIMIT 1
            ];
            WalletLedgerService.credit(
                wallet.Id, 1000, 'Top-up',
                'LEGACY-DASH-FUND-' + String.valueOf(contributionId),
                'Legacy payment test funding'
            );
            Ledger_Entry__c legacyPayment = WalletLedgerService.debit(
                wallet.Id, 1000, 'Contribution',
                'CONTRIB-' + String.valueOf(contributionId),
                'Legacy contribution payment'
            );
            System.assertEquals(null, legacyPayment.Contribution__c);
            LedgerReversalService.reverseEntry(legacyPayment.Id, 'Legacy reversal test');

            ChairmanDashboardService.ContributionPage page =
                ChairmanDashboardService.getContributions(dashboardGroupId(), 'All', 0, 25);
            ChairmanDashboardService.PaymentPage paymentPage =
                ChairmanDashboardService.getPayments(dashboardGroupId(), 0, 25);
            System.assertEquals(1, paymentPage.totalRows,
                'Legacy ledger entries without the contribution lookup use the contribution-record fallback.');
            System.assertEquals('Contribution record', paymentPage.rows[0].entryType);
            System.assertEquals(0, paymentPage.rows[0].amount);
            System.assertEquals('Reversed', paymentPage.rows[0].status);
            System.assertEquals(0, page.rows[0].amountPaid,
                'The paged contribution detail must resolve an older reversal by its deterministic reference.');
            System.assertEquals('Reversed', page.rows[0].status);

            ChairmanDashboardService.Overview overview =
                ChairmanDashboardService.getOverview();
            System.assertEquals(0, overview.totalCollected,
                'A legacy reference-only reversal must reduce portfolio net collections.');
            System.assertEquals(5000, overview.outstandingAmount,
                'A legacy reversal must restore the reversed amount to outstanding.');
            Decimal currentMonthCollections = 0;
            for (ChairmanDashboardService.TrendPoint point : overview.trend) {
                if (point.yearNumber == Date.today().year() &&
                    point.monthNumber == Date.today().month()) {
                    currentMonthCollections = point.collected;
                }
            }
            System.assertEquals(0, currentMonthCollections,
                'The legacy reversal must be netted in its ledger posting month.');
        }
    }
}
