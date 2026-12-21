/**
 * Read-only chairman reporting. Every group-specific method authorizes the
 * requested group before reading its records. System-mode reads are narrowly
 * scoped to that authorized group's cycles and contributions.
 */
public without sharing class ChairmanDashboardService {
    private static final Integer DEFAULT_PAGE_SIZE = 25;
    private static final Integer MAX_PAGE_SIZE = 100;

    public class Overview {
        @AuraEnabled public Boolean isPlatformAdmin { get; set; }
        @AuraEnabled public Integer groupCount { get; set; }
        @AuraEnabled public Integer activeGroupCount { get; set; }
        @AuraEnabled public Integer memberCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer pendingContributionCount { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal totalCollected { get; set; }
        @AuraEnabled public Decimal outstandingAmount { get; set; }
        @AuraEnabled public Decimal collectionRatePercent { get; set; }
        @AuraEnabled public List<GroupSummary> groups { get; set; }
        @AuraEnabled public List<TrendPoint> trend { get; set; }
    }

    public class GroupSummary {
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String groupType { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String frequency { get; set; }
        @AuraEnabled public Integer memberCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer pendingContributionCount { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal collectedAmount { get; set; }
        @AuraEnabled public Decimal outstandingAmount { get; set; }
        @AuraEnabled public Decimal collectionRatePercent { get; set; }
    }

    public class TrendPoint {
        @AuraEnabled public Integer yearNumber { get; set; }
        @AuraEnabled public Integer monthNumber { get; set; }
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public Decimal collected { get; set; }
    }

    public class FinancialSummary {
        @AuraEnabled public String scopeLabel { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal totalCollected { get; set; }
        @AuraEnabled public Decimal outstanding { get; set; }
        @AuraEnabled public Decimal collectionRatePercent { get; set; }
        @AuraEnabled public Decimal payoutsPaid { get; set; }
        @AuraEnabled public Decimal payoutsPending { get; set; }
        @AuraEnabled public Decimal payoutsFailed { get; set; }
        @AuraEnabled public Decimal payoutsReversed { get; set; }
    }

    public class CycleRow {
        @AuraEnabled public Id cycleId { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Date startDate { get; set; }
        @AuraEnabled public Date endDate { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String contributionFrequency { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal totalCollected { get; set; }
        @AuraEnabled public Decimal outstanding { get; set; }
    }

    public class GroupDashboard {
        @AuraEnabled public GroupSummary groupSummary { get; set; }
        @AuraEnabled public FinancialSummary financials { get; set; }
        @AuraEnabled public List<TrendPoint> trend { get; set; }
        @AuraEnabled public List<CycleRow> cycles { get; set; }
        @AuraEnabled public List<PayoutRow> payouts { get; set; }
    }

    public class MemberRow {
        @AuraEnabled public Id membershipId { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Date joinDate { get; set; }
    }

    public class ContributionRow {
        @AuraEnabled public Id contributionId { get; set; }
        @AuraEnabled public String contributionNumber { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public Date dueDate { get; set; }
        @AuraEnabled public Date paidDate { get; set; }
        @AuraEnabled public Decimal amountDue { get; set; }
        @AuraEnabled public Decimal amountPaid { get; set; }
        @AuraEnabled public Decimal outstanding { get; set; }
        @AuraEnabled public String status { get; set; }
    }

    public class PaymentRow {
        @AuraEnabled public String rowKey { get; set; }
        @AuraEnabled public Id ledgerEntryId { get; set; }
        @AuraEnabled public Id contributionId { get; set; }
        @AuraEnabled public String contributionNumber { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public DateTime transactionDate { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public String entryType { get; set; }
        @AuraEnabled public String narration { get; set; }
        @AuraEnabled public String status { get; set; }
    }

    public class PayoutRow {
        @AuraEnabled public Id payoutId { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Date paidDate { get; set; }
    }

    public class MemberPage {
        @AuraEnabled public List<MemberRow> rows { get; set; }
        @AuraEnabled public Integer totalRows { get; set; }
        @AuraEnabled public Integer pageNumber { get; set; }
        @AuraEnabled public Integer pageSize { get; set; }
    }

    public class ContributionPage {
        @AuraEnabled public List<ContributionRow> rows { get; set; }
        @AuraEnabled public Integer totalRows { get; set; }
        @AuraEnabled public Integer pageNumber { get; set; }
        @AuraEnabled public Integer pageSize { get; set; }
    }

    public class PaymentPage {
        @AuraEnabled public List<PaymentRow> rows { get; set; }
        @AuraEnabled public Integer totalRows { get; set; }
        @AuraEnabled public Integer pageNumber { get; set; }
        @AuraEnabled public Integer pageSize { get; set; }
    }

    private class Totals {
        Decimal due = 0;
        Decimal collected = 0;
        Decimal outstanding = 0;
        Integer pendingCount = 0;
    }

    public static Overview getOverview() {
        requireChairmanDashboardAccess();
        requireDashboardReadAccess();
        Boolean platformAdmin = FeatureManagement.checkPermission('Adashe_Platform_Admin');
        Boolean chairman = FeatureManagement.checkPermission('Adashe_Chairman_Dashboard');
        List<Savings_Group__c> groups;
        if (platformAdmin && chairman) {
            groups = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Platform_Administrator__c = :UserInfo.getUserId()
                   OR Admin__c = :UserInfo.getUserId()
                WITH SYSTEM_MODE
                ORDER BY Name
            ];
        } else if (platformAdmin) {
            groups = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Platform_Administrator__c = :UserInfo.getUserId()
                WITH SYSTEM_MODE
                ORDER BY Name
            ];
        } else {
            groups = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Admin__c = :UserInfo.getUserId()
                WITH SYSTEM_MODE
                ORDER BY Name
            ];
        }

        Overview result = new Overview();
        result.isPlatformAdmin = platformAdmin;
        result.groupCount = groups.size();
        result.activeGroupCount = 0;
        result.memberCount = 0;
        result.activeCycleCount = 0;
        result.pendingContributionCount = 0;
        result.totalDue = 0;
        result.totalCollected = 0;
        result.outstandingAmount = 0;
        result.collectionRatePercent = 0;
        result.groups = new List<GroupSummary>();
        result.trend = emptyTrend();

        Set<Id> groupIds = new Set<Id>();
        Map<Id, GroupSummary> summaries = new Map<Id, GroupSummary>();
        for (Savings_Group__c groupRecord : groups) {
            groupIds.add(groupRecord.Id);
            GroupSummary summary = new GroupSummary();
            summary.groupId = groupRecord.Id;
            summary.groupName = groupRecord.Name;
            summary.groupType = groupRecord.Group_Type__c;
            summary.status = groupRecord.Status__c;
            summary.contributionAmount = groupRecord.Contribution_Amount__c;
            summary.frequency = groupRecord.Frequency__c;
            summary.memberCount = 0;
            summary.activeCycleCount = 0;
            summary.pendingContributionCount = 0;
            summary.totalDue = 0;
            summary.collectedAmount = 0;
            summary.outstandingAmount = 0;
            summary.collectionRatePercent = 0;
            summaries.put(groupRecord.Id, summary);
            result.groups.add(summary);
            if (groupRecord.Status__c == 'Active') result.activeGroupCount++;
        }
        if (groupIds.isEmpty()) return result;

        List<Savings_Cycle__c> cycles = [
            SELECT Id, Savings_Group__c, Status__c
            FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :groupIds
            WITH SYSTEM_MODE
        ];
        Set<Id> cycleIds = new Set<Id>();
        for (Savings_Cycle__c cycle : cycles) {
            cycleIds.add(cycle.Id);
            if (cycle.Status__c == 'Active') {
                summaries.get(cycle.Savings_Group__c).activeCycleCount++;
                result.activeCycleCount++;
            }
        }

        for (AggregateResult memberAggregate : [
            SELECT Savings_Group__c groupId,
                   COUNT_DISTINCT(Member__c) memberCount
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH SYSTEM_MODE
            GROUP BY Savings_Group__c
        ]) {
            Id groupId = (Id)memberAggregate.get('groupId');
            summaries.get(groupId).memberCount =
                (Integer)memberAggregate.get('memberCount');
        }
        List<AggregateResult> portfolioMemberAggregate = [
            SELECT COUNT_DISTINCT(Member__c) memberCount
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH SYSTEM_MODE
        ];
        result.memberCount = portfolioMemberAggregate.isEmpty()
            ? 0 : (Integer)portfolioMemberAggregate[0].get('memberCount');

        Map<Id, Totals> totalsByCycle = getContributionTotalsByCycle(cycleIds);
        Map<Id, Totals> totalsByGroup = new Map<Id, Totals>();
        for (Savings_Cycle__c cycle : cycles) {
            Totals cycleTotals = totalsByCycle.get(cycle.Id);
            if (cycleTotals == null) continue;
            if (!totalsByGroup.containsKey(cycle.Savings_Group__c)) {
                totalsByGroup.put(cycle.Savings_Group__c, new Totals());
            }
            Totals groupTotals = totalsByGroup.get(cycle.Savings_Group__c);
            groupTotals.due += cycleTotals.due;
            groupTotals.collected += cycleTotals.collected;
            groupTotals.outstanding += cycleTotals.outstanding;
            groupTotals.pendingCount += cycleTotals.pendingCount;
        }
        for (Id groupId : groupIds) {
            Totals totals = totalsByGroup.get(groupId);
            if (totals == null) continue;
            GroupSummary summary = summaries.get(groupId);
            summary.totalDue = totals.due;
            summary.collectedAmount = totals.collected;
            summary.outstandingAmount = totals.outstanding;
            summary.pendingContributionCount = totals.pendingCount;
            summary.collectionRatePercent = percentage(totals.collected, totals.due);
            result.totalDue += totals.due;
            result.totalCollected += totals.collected;
            result.outstandingAmount += totals.outstanding;
            result.pendingContributionCount += totals.pendingCount;
        }
        result.collectionRatePercent = percentage(result.totalCollected, result.totalDue);
        result.trend = makeTrend(cycleIds);
        return result;
    }

    public static GroupDashboard getGroupDashboard(Id groupId) {
        Savings_Group__c groupRecord = authorizeAndGetGroup(groupId);
        Set<Id> groupIds = new Set<Id>{ groupRecord.Id };
        List<Savings_Cycle__c> cycles = getCyclesForGroups(groupIds);
        Set<Id> cycleIds = new Set<Id>();
        for (Savings_Cycle__c cycle : cycles) {
            cycleIds.add(cycle.Id);
        }
        Map<Id, Totals> totalsByCycle = getContributionTotalsByCycle(cycleIds);
        Totals totals = new Totals();
        for (Id cycleId : cycleIds) {
            Totals cycleTotals = totalsByCycle.get(cycleId);
            if (cycleTotals == null) continue;
            totals.due += cycleTotals.due;
            totals.collected += cycleTotals.collected;
            totals.outstanding += cycleTotals.outstanding;
            totals.pendingCount += cycleTotals.pendingCount;
        }

        GroupDashboard result = new GroupDashboard();
        result.groupSummary = makeGroupSummary(groupRecord, cycles, totals);
        result.financials = makeFinancialSummary(cycles, totals);
        result.trend = makeTrend(cycleIds);
        result.cycles = makeCycleRows(cycles, totalsByCycle);
        result.payouts = getPayoutRows(groupIds);
        return result;
    }

    public static MemberPage getMembers(Id groupId, Integer requestedPage, Integer requestedSize) {
        authorizeAndGetGroup(groupId);
        Integer pageSize = safePageSize(requestedSize);
        Integer pageNumber = safePage(requestedPage, pageSize);
        Integer rowOffset = pageNumber * pageSize;
        MemberPage result = new MemberPage();
        result.rows = new List<MemberRow>();
        result.totalRows = [
            SELECT COUNT()
            FROM Membership__c
            WHERE Savings_Group__c = :groupId
            WITH USER_MODE
        ];
        result.pageNumber = pageNumber;
        result.pageSize = pageSize;
        List<Membership__c> membershipRecords = [
            SELECT Id, Member__c, Status__c, Join_Date__c
            FROM Membership__c
            WHERE Savings_Group__c = :groupId
            WITH USER_MODE
            ORDER BY Join_Date__c DESC, Id
            LIMIT :pageSize OFFSET :rowOffset
        ];
        Set<Id> memberIds = new Set<Id>();
        for (Membership__c membership : membershipRecords) memberIds.add(membership.Member__c);
        Map<Id, String> memberNames = new Map<Id, String>();
        if (!memberIds.isEmpty()) {
            // Group authorization above scopes this system-mode name lookup to
            // members of the one group the current chairman administers.
            for (Member__c member : [
                SELECT Id, Name FROM Member__c WHERE Id IN :memberIds WITH SYSTEM_MODE
            ]) memberNames.put(member.Id, member.Name);
        }
        for (Membership__c membership : membershipRecords) {
            MemberRow row = new MemberRow();
            row.membershipId = membership.Id;
            row.memberName = memberNames.get(membership.Member__c);
            row.status = membership.Status__c;
            row.joinDate = membership.Join_Date__c;
            result.rows.add(row);
        }
        return result;
    }

    public static ContributionPage getContributions(
        Id groupId, String requestedStatus, Integer requestedPage, Integer requestedSize
    ) {
        authorizeAndGetGroup(groupId);
        String statusFilter = normalizeContributionStatus(requestedStatus);
        Integer pageSize = safePageSize(requestedSize);
        Integer pageNumber = safePage(requestedPage, pageSize);
        Integer rowOffset = pageNumber * pageSize;
        Set<Id> cycleIds = cycleIdsForGroup(groupId);
        ContributionPage result = new ContributionPage();
        result.rows = new List<ContributionRow>();
        result.pageNumber = pageNumber;
        result.pageSize = pageSize;
        result.totalRows = countContributions(cycleIds, statusFilter);
        if (cycleIds.isEmpty()) return result;

        String statusClause = statusFilter == 'All'
            ? '' : ' AND Status__c = \'' + String.escapeSingleQuotes(statusFilter) + '\'';
        String queryText = 'SELECT Id, Name, Membership__r.Member__r.Name, ' +
            'Savings_Cycle__r.Name, Due_Date__c, Paid_Date__c, Amount_Due__c, ' +
            'Amount_Paid__c, Status__c, Savings_Cycle__c ' +
            'FROM Contribution__c WHERE Savings_Cycle__c IN :cycleIds' +
            statusClause + ' WITH SYSTEM_MODE ORDER BY Due_Date__c DESC, Id ' +
            'LIMIT ' + pageSize + ' OFFSET ' + rowOffset;
        List<Contribution__c> records = Database.query(queryText);
        Map<Id, Decimal> reversed = findReversedContributionAmounts(records);
        for (Contribution__c contribution : records) {
            ContributionRow row = new ContributionRow();
            row.contributionId = contribution.Id;
            row.contributionNumber = contribution.Name;
            row.memberName = contribution.Membership__r == null || contribution.Membership__r.Member__r == null
                ? 'Member unavailable' : contribution.Membership__r.Member__r.Name;
            row.cycleName = contribution.Savings_Cycle__r.Name;
            row.dueDate = contribution.Due_Date__c;
            row.paidDate = contribution.Paid_Date__c;
            row.amountDue = nz(contribution.Amount_Due__c);
            row.amountPaid = recordedPaidAmount(contribution, reversed);
            row.outstanding = contribution.Status__c == 'Waived'
                ? 0 : Math.max(row.amountDue - row.amountPaid, 0);
            Decimal reversedAmount = nz(reversed.get(contribution.Id));
            if (reversedAmount > 0 && row.amountPaid <= 0) {
                row.status = 'Reversed';
            } else if (reversedAmount > 0) {
                row.status = 'Partially reversed';
            } else {
                row.status = contribution.Status__c;
            }
            result.rows.add(row);
        }
        return result;
    }

    public static PaymentPage getPayments(Id groupId, Integer requestedPage, Integer requestedSize) {
        authorizeAndGetGroup(groupId);
        Integer pageSize = safePageSize(requestedSize);
        Integer pageNumber = safePage(requestedPage, pageSize);
        Integer rowOffset = pageNumber * pageSize;
        Integer fetchLimit = rowOffset + pageSize;
        Set<Id> cycleIds = cycleIdsForGroup(groupId);
        PaymentPage result = new PaymentPage();
        result.rows = new List<PaymentRow>();
        result.pageNumber = pageNumber;
        result.pageSize = pageSize;
        if (cycleIds.isEmpty()) {
            result.totalRows = 0;
            return result;
        }

        Integer ledgerCount = [
            SELECT COUNT()
            FROM Ledger_Entry__c
            WHERE Contribution__r.Savings_Cycle__c IN :cycleIds
              AND Contribution__c != null
              AND Category__c IN ('Contribution', 'Reversal')
            WITH SYSTEM_MODE
        ];
        Integer manualCount = [
            SELECT COUNT()
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Status__c != 'Waived'
              AND Amount_Paid__c > 0
              AND Id NOT IN (
                  SELECT Contribution__c FROM Ledger_Entry__c
                  WHERE Contribution__c != null AND Category__c = 'Contribution'
              )
            WITH SYSTEM_MODE
        ];
        result.totalRows = ledgerCount + manualCount;

        List<PaymentRow> ledgerRows = new List<PaymentRow>();
        for (Ledger_Entry__c entry : [
            SELECT Id, Contribution__c, Contribution__r.Name,
                   Contribution__r.Membership__r.Member__r.Name,
                   Contribution__r.Savings_Cycle__r.Name,
                   CreatedDate, Amount__c, Entry_Type__c, Category__c,
                   Narration__c
            FROM Ledger_Entry__c
            WHERE Contribution__r.Savings_Cycle__c IN :cycleIds
              AND Contribution__c != null
              AND Category__c IN ('Contribution', 'Reversal')
            WITH SYSTEM_MODE
            ORDER BY CreatedDate DESC, Id DESC
            LIMIT :fetchLimit
        ]) {
            PaymentRow row = new PaymentRow();
            row.rowKey = 'LEDGER-' + String.valueOf(entry.Id);
            row.ledgerEntryId = entry.Id;
            row.contributionId = entry.Contribution__c;
            row.contributionNumber = entry.Contribution__r.Name;
            row.memberName = entry.Contribution__r.Membership__r.Member__r.Name;
            row.cycleName = entry.Contribution__r.Savings_Cycle__r.Name;
            row.transactionDate = entry.CreatedDate;
            row.amount = entry.Category__c == 'Reversal'
                ? -nz(entry.Amount__c) : nz(entry.Amount__c);
            row.entryType = entry.Entry_Type__c;
            row.narration = entry.Narration__c;
            row.status = entry.Category__c == 'Reversal' ? 'Reversal' : 'Recorded';
            ledgerRows.add(row);
        }

        List<PaymentRow> manualRows = new List<PaymentRow>();
        List<Contribution__c> manualContributions = [
            SELECT Id, Name, Membership__r.Member__r.Name,
                   Savings_Cycle__r.Name, Paid_Date__c, Amount_Paid__c,
                   LastModifiedDate
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Status__c != 'Waived'
              AND Amount_Paid__c > 0
              AND Id NOT IN (
                  SELECT Contribution__c FROM Ledger_Entry__c
                  WHERE Contribution__c != null AND Category__c = 'Contribution'
              )
            WITH SYSTEM_MODE
            ORDER BY Paid_Date__c DESC NULLS LAST, LastModifiedDate DESC, Id DESC
            LIMIT :fetchLimit
        ];
        Map<Id, Decimal> manualReversedAmounts =
            findReversedContributionAmounts(manualContributions);
        for (Contribution__c contribution : manualContributions) {
            Decimal paidAmount = nz(contribution.Amount_Paid__c);
            Decimal reversedAmount = nz(manualReversedAmounts.get(contribution.Id));
            Decimal netPaidAmount = Math.max(paidAmount - reversedAmount, 0);
            PaymentRow row = new PaymentRow();
            row.rowKey = 'MANUAL-' + String.valueOf(contribution.Id);
            row.contributionId = contribution.Id;
            row.contributionNumber = contribution.Name;
            row.memberName = contribution.Membership__r.Member__r.Name;
            row.cycleName = contribution.Savings_Cycle__r.Name;
            row.transactionDate = contribution.Paid_Date__c == null
                ? contribution.LastModifiedDate
                : DateTime.newInstance(
                    contribution.Paid_Date__c, Time.newInstance(23, 59, 59, 999)
                );
            row.amount = netPaidAmount;
            row.entryType = 'Contribution record';
            row.narration = reversedAmount > 0
                ? 'Contribution amount net of legacy ledger reversals'
                : 'Payment date and amount recorded on the contribution';
            row.status = reversedAmount > 0 && netPaidAmount == 0
                ? 'Reversed'
                : (reversedAmount > 0 ? 'Partially reversed' : 'Recorded');
            manualRows.add(row);
        }

        Integer ledgerIndex = 0;
        Integer manualIndex = 0;
        Integer combinedIndex = 0;
        while ((ledgerIndex < ledgerRows.size() || manualIndex < manualRows.size()) &&
               result.rows.size() < pageSize) {
            PaymentRow nextRow;
            if (manualIndex >= manualRows.size()) {
                nextRow = ledgerRows[ledgerIndex++];
            } else if (ledgerIndex >= ledgerRows.size()) {
                nextRow = manualRows[manualIndex++];
            } else if (ledgerRows[ledgerIndex].transactionDate >=
                       manualRows[manualIndex].transactionDate) {
                nextRow = ledgerRows[ledgerIndex++];
            } else {
                nextRow = manualRows[manualIndex++];
            }
            if (combinedIndex >= rowOffset) result.rows.add(nextRow);
            combinedIndex++;
        }
        return result;
    }

    private static Savings_Group__c authorizeAndGetGroup(Id groupId) {
        requireChairmanDashboardAccess();
        requireDashboardReadAccess();
        GroupOperationAuthorization.requireAdministrator(groupId);
        List<Savings_Group__c> groups = [
            SELECT Id, Name, Group_Type__c, Status__c,
                   Contribution_Amount__c, Frequency__c
            FROM Savings_Group__c
            WHERE Id = :groupId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (groups.isEmpty()) throw handled('This savings group is unavailable.');
        return groups[0];
    }

    private static void requireChairmanDashboardAccess() {
        if (!FeatureManagement.checkPermission('Adashe_Chairman_Dashboard') &&
            !FeatureManagement.checkPermission('Adashe_Platform_Admin')) {
            throw handled('You are not authorized to access the chairman dashboard.');
        }
    }

    private static void requireDashboardReadAccess() {
        if (!Schema.sObjectType.Savings_Group__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.isAccessible() ||
            !Schema.sObjectType.Member__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.isAccessible()) {
            throw handled('Your portal profile is missing read access required for this dashboard. Contact Adashe staff.');
        }
        if (!Schema.sObjectType.Savings_Group__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Admin__c.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Group_Type__c.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Contribution_Amount__c.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Frequency__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.fields.Member__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.fields.Savings_Group__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.fields.Join_Date__c.isAccessible() ||
            !Schema.sObjectType.Member__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Savings_Group__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Start_Date__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.End_Date__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Contribution_Amount_Snapshot__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Contribution_Frequency_Snapshot__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Savings_Cycle__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Membership__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Amount_Due__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Amount_Paid__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Due_Date__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Paid_Date__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Total__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Savings_Cycle__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Membership__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Paid_Date__c.isAccessible()) {
            throw handled('Your portal profile is missing field access required for this dashboard. Contact Adashe staff.');
        }
    }

    private static List<Savings_Cycle__c> getCyclesForGroups(Set<Id> groupIds) {
        if (groupIds.isEmpty()) return new List<Savings_Cycle__c>();
        return [
            SELECT Id, Name, Savings_Group__c, Status__c,
                   Start_Date__c, End_Date__c,
                   Contribution_Amount_Snapshot__c,
                   Contribution_Frequency_Snapshot__c
            FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :groupIds
            WITH SYSTEM_MODE
            ORDER BY Start_Date__c DESC, Name
        ];
    }

    private static Set<Id> cycleIdsForGroup(Id groupId) {
        Set<Id> result = new Set<Id>();
        for (Savings_Cycle__c cycle : [
            SELECT Id FROM Savings_Cycle__c
            WHERE Savings_Group__c = :groupId
            WITH SYSTEM_MODE
        ]) result.add(cycle.Id);
        return result;
    }

    private static Map<Id, Totals> getContributionTotalsByCycle(Set<Id> cycleIds) {
        Map<Id, Totals> result = new Map<Id, Totals>();
        if (cycleIds == null || cycleIds.isEmpty()) return result;

        for (AggregateResult row : [
            SELECT Savings_Cycle__c cycleId,
                   SUM(Amount_Due__c) dueAmount,
                   COUNT(Id) rowCount
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Status__c != 'Waived'
            WITH SYSTEM_MODE
            GROUP BY Savings_Cycle__c
        ]) {
            Id cycleId = (Id)row.get('cycleId');
            if (!result.containsKey(cycleId)) result.put(cycleId, new Totals());
            Totals totals = result.get(cycleId);
            totals.due = nz((Decimal)row.get('dueAmount'));
        }
        for (AggregateResult row : [
            SELECT Savings_Cycle__c cycleId,
                   SUM(Amount_Paid__c) paidAmount
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Status__c != 'Waived'
            WITH SYSTEM_MODE
            GROUP BY Savings_Cycle__c
        ]) {
            Id cycleId = (Id)row.get('cycleId');
            if (!result.containsKey(cycleId)) result.put(cycleId, new Totals());
            result.get(cycleId).collected = nz((Decimal)row.get('paidAmount'));
        }
        for (AggregateResult row : [
            SELECT Savings_Cycle__c cycleId, Status__c statusValue,
                   COUNT(Id) rowCount
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Status__c IN ('Pending', 'Late')
            WITH SYSTEM_MODE
            GROUP BY Savings_Cycle__c, Status__c
        ]) {
            Id cycleId = (Id)row.get('cycleId');
            if (!result.containsKey(cycleId)) result.put(cycleId, new Totals());
            result.get(cycleId).pendingCount += (Integer)row.get('rowCount');
        }
        for (Totals totals : result.values()) {
            totals.outstanding = Math.max(totals.due - totals.collected, 0);
        }

        for (AggregateResult row : [
            SELECT Contribution__r.Savings_Cycle__c cycleId,
                   SUM(Amount__c) reversedAmount
            FROM Ledger_Entry__c
            WHERE Contribution__r.Savings_Cycle__c IN :cycleIds
              AND Contribution__c != null
              AND Category__c = 'Reversal'
            WITH SYSTEM_MODE
            GROUP BY Contribution__r.Savings_Cycle__c
        ]) {
            Id cycleId = (Id)row.get('cycleId');
            if (!result.containsKey(cycleId)) result.put(cycleId, new Totals());
            Totals totals = result.get(cycleId);
            Decimal reversedAmount = nz((Decimal)row.get('reversedAmount'));
            totals.collected = Math.max(totals.collected - reversedAmount, 0);
            totals.outstanding += reversedAmount;
        }
        for (AggregateResult row : [
            SELECT Contribution__r.Savings_Cycle__c cycleId,
                   COUNT_DISTINCT(Contribution__c) reversedCount
            FROM Ledger_Entry__c
            WHERE Contribution__r.Savings_Cycle__c IN :cycleIds
              AND Contribution__c != null
              AND Category__c = 'Reversal'
              AND Contribution__r.Status__c NOT IN ('Pending', 'Late')
            WITH SYSTEM_MODE
            GROUP BY Contribution__r.Savings_Cycle__c
        ]) {
            Id cycleId = (Id)row.get('cycleId');
            if (!result.containsKey(cycleId)) result.put(cycleId, new Totals());
            result.get(cycleId).pendingCount += (Integer)row.get('reversedCount');
        }

        List<Contribution__c> legacyPaidContributions = [
            SELECT Id, Savings_Cycle__c, Status__c
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Amount_Paid__c > 0
              AND Status__c != 'Waived'
            WITH SYSTEM_MODE
        ];
        Map<Id, Id> legacyOriginals =
            findLegacyOriginalEntryContributions(legacyPaidContributions);
        if (!legacyOriginals.isEmpty()) {
            Map<Id, Decimal> legacyReversedByContribution =
                new Map<Id, Decimal>();
            for (Ledger_Entry__c reversal : [
                SELECT Reversal_Of__c, Amount__c
                FROM Ledger_Entry__c
                WHERE Reversal_Of__c IN :legacyOriginals.keySet()
                  AND Category__c = 'Reversal'
                  AND Contribution__c = null
                WITH SYSTEM_MODE
            ]) {
                Id contributionId = legacyOriginals.get(reversal.Reversal_Of__c);
                legacyReversedByContribution.put(
                    contributionId,
                    nz(legacyReversedByContribution.get(contributionId)) +
                        nz(reversal.Amount__c)
                );
            }
            for (Contribution__c contribution : legacyPaidContributions) {
                Decimal reversedAmount =
                    nz(legacyReversedByContribution.get(contribution.Id));
                if (reversedAmount <= 0) continue;
                Totals totals = result.get(contribution.Savings_Cycle__c);
                if (totals == null) {
                    totals = new Totals();
                    result.put(contribution.Savings_Cycle__c, totals);
                }
                totals.collected = Math.max(totals.collected - reversedAmount, 0);
                totals.outstanding += reversedAmount;
                if (contribution.Status__c != 'Pending' &&
                    contribution.Status__c != 'Late') {
                    totals.pendingCount++;
                }
            }
        }

        return result;
    }

    private static Map<Id, Id> findLegacyOriginalEntryContributions(
        List<Contribution__c> contributions
    ) {
        Map<Id, Id> result = new Map<Id, Id>();
        if (contributions == null || contributions.isEmpty()) return result;
        Map<String, Id> contributionByReference = new Map<String, Id>();
        Set<String> references = new Set<String>();
        for (Contribution__c contribution : contributions) {
            String reference = 'CONTRIB-' + String.valueOf(contribution.Id);
            references.add(reference);
            contributionByReference.put(reference, contribution.Id);
        }
        for (Ledger_Entry__c entry : [
            SELECT Id, Reference__c
            FROM Ledger_Entry__c
            WHERE Reference__c IN :references
              AND Category__c = 'Contribution'
              AND Entry_Type__c = 'Debit'
              AND Contribution__c = null
            WITH SYSTEM_MODE
        ]) {
            Id contributionId = contributionByReference.get(entry.Reference__c);
            if (contributionId != null) result.put(entry.Id, contributionId);
        }
        return result;
    }

    private static Map<Id, Decimal> findReversedContributionAmounts(
        List<Contribution__c> contributions
    ) {
        Map<Id, Decimal> result = new Map<Id, Decimal>();
        if (contributions.isEmpty()) return result;
        Map<String, Id> contributionByReference = new Map<String, Id>();
        Set<String> references = new Set<String>();
        for (Contribution__c contribution : contributions) {
            String reference = 'CONTRIB-' + String.valueOf(contribution.Id);
            references.add(reference);
            contributionByReference.put(reference, contribution.Id);
        }
        Map<Id, Id> originalEntryToContribution = new Map<Id, Id>();
        for (Ledger_Entry__c entry : [
            SELECT Id, Reference__c
            FROM Ledger_Entry__c
            WHERE Reference__c IN :references
              AND Category__c = 'Contribution'
              AND Entry_Type__c = 'Debit'
            WITH SYSTEM_MODE
        ]) {
            Id contributionId = contributionByReference.get(entry.Reference__c);
            if (contributionId != null) originalEntryToContribution.put(entry.Id, contributionId);
        }
        if (originalEntryToContribution.isEmpty()) return result;
        for (Ledger_Entry__c reversal : [
            SELECT Reversal_Of__c, Amount__c
            FROM Ledger_Entry__c
            WHERE Reversal_Of__c IN :originalEntryToContribution.keySet()
              AND Category__c = 'Reversal'
            WITH SYSTEM_MODE
        ]) {
            Id contributionId = originalEntryToContribution.get(reversal.Reversal_Of__c);
            if (contributionId != null) {
                result.put(contributionId,
                    nz(result.get(contributionId)) + nz(reversal.Amount__c));
            }
        }
        return result;
    }

    private static Id contributionIdFromLedgerReference(String reference) {
        String prefix = 'CONTRIB-';
        if (String.isBlank(reference) || !reference.startsWith(prefix)) return null;
        try {
            return (Id)reference.substring(prefix.length());
        } catch (Exception invalidReference) {
            return null;
        }
    }

    private static Decimal recordedPaidAmount(
        Contribution__c contribution, Map<Id, Decimal> reversed
    ) {
        Decimal netPaid = nz(contribution.Amount_Paid__c) -
            nz(reversed.get(contribution.Id));
        return Math.max(netPaid, 0);
    }

    private static GroupSummary makeGroupSummary(
        Savings_Group__c groupRecord, List<Savings_Cycle__c> cycles, Totals totals
    ) {
        GroupSummary result = new GroupSummary();
        result.groupId = groupRecord.Id;
        result.groupName = groupRecord.Name;
        result.groupType = groupRecord.Group_Type__c;
        result.status = groupRecord.Status__c;
        result.contributionAmount = groupRecord.Contribution_Amount__c;
        result.frequency = groupRecord.Frequency__c;
        result.memberCount = activeMemberCount(groupRecord.Id);
        result.activeCycleCount = 0;
        for (Savings_Cycle__c cycle : cycles) if (cycle.Status__c == 'Active') result.activeCycleCount++;
        result.pendingContributionCount = totals.pendingCount;
        result.totalDue = totals.due;
        result.collectedAmount = totals.collected;
        result.outstandingAmount = totals.outstanding;
        result.collectionRatePercent = percentage(totals.collected, totals.due);
        return result;
    }

    private static Integer activeMemberCount(Id groupId) {
        List<AggregateResult> memberAggregate = [
            SELECT COUNT_DISTINCT(Member__c) memberCount
            FROM Membership__c
            WHERE Savings_Group__c = :groupId AND Status__c = 'Active'
            WITH SYSTEM_MODE
        ];
        return memberAggregate.isEmpty()
            ? 0 : (Integer)memberAggregate[0].get('memberCount');
    }

    private static FinancialSummary makeFinancialSummary(
        List<Savings_Cycle__c> cycles, Totals totals
    ) {
        FinancialSummary result = new FinancialSummary();
        result.scopeLabel = 'All recorded cycles';
        result.totalDue = totals.due;
        result.totalCollected = totals.collected;
        result.outstanding = totals.outstanding;
        result.collectionRatePercent = percentage(totals.collected, totals.due);
        result.payoutsPaid = 0;
        result.payoutsPending = 0;
        result.payoutsFailed = 0;
        result.payoutsReversed = 0;
        Set<Id> cycleIds = new Set<Id>();
        for (Savings_Cycle__c cycle : cycles) cycleIds.add(cycle.Id);
        if (cycleIds.isEmpty()) return result;
        for (AggregateResult payoutAggregate : [
            SELECT Status__c statusValue, SUM(Total__c) amountTotal
            FROM Payout__c
            WHERE Savings_Cycle__c IN :cycleIds
            WITH SYSTEM_MODE
            GROUP BY Status__c
        ]) {
            Decimal amountTotal = nz((Decimal)payoutAggregate.get('amountTotal'));
            String statusValue = (String)payoutAggregate.get('statusValue');
            if (statusValue == 'Paid') result.payoutsPaid += amountTotal;
            else if (statusValue == 'Pending') result.payoutsPending += amountTotal;
            else if (statusValue == 'Failed') result.payoutsFailed += amountTotal;
            else if (statusValue == 'Reversed') result.payoutsReversed += amountTotal;
        }
        return result;
    }

    private static List<CycleRow> makeCycleRows(
        List<Savings_Cycle__c> cycles, Map<Id, Totals> totalsByCycle
    ) {
        List<CycleRow> rows = new List<CycleRow>();
        for (Savings_Cycle__c cycle : cycles) {
            CycleRow row = new CycleRow();
            row.cycleId = cycle.Id;
            row.cycleName = cycle.Name;
            row.status = cycle.Status__c;
            row.startDate = cycle.Start_Date__c;
            row.endDate = cycle.End_Date__c;
            row.contributionAmount = cycle.Contribution_Amount_Snapshot__c;
            row.contributionFrequency = cycle.Contribution_Frequency_Snapshot__c;
            Totals totals = totalsByCycle.get(cycle.Id);
            row.totalDue = totals == null ? 0 : totals.due;
            row.totalCollected = totals == null ? 0 : totals.collected;
            row.outstanding = totals == null ? 0 : totals.outstanding;
            rows.add(row);
        }
        return rows;
    }

    private static List<PayoutRow> getPayoutRows(Set<Id> groupIds) {
        Set<Id> cycleIds = new Set<Id>();
        for (Savings_Cycle__c cycle : getCyclesForGroups(groupIds)) cycleIds.add(cycle.Id);
        List<PayoutRow> rows = new List<PayoutRow>();
        if (cycleIds.isEmpty()) return rows;
        for (Payout__c payout : [
            SELECT Id, Membership__r.Member__r.Name,
                   Savings_Cycle__r.Name, Total__c, Status__c, Paid_Date__c
            FROM Payout__c
            WHERE Savings_Cycle__c IN :cycleIds
            WITH SYSTEM_MODE
            ORDER BY Paid_Date__c DESC NULLS LAST, CreatedDate DESC
            LIMIT 100
        ]) {
            PayoutRow row = new PayoutRow();
            row.payoutId = payout.Id;
            row.memberName = payout.Membership__r == null || payout.Membership__r.Member__r == null
                ? 'Member unavailable' : payout.Membership__r.Member__r.Name;
            row.cycleName = payout.Savings_Cycle__r.Name;
            row.amount = nz(payout.Total__c);
            row.status = payout.Status__c;
            row.paidDate = payout.Paid_Date__c;
            rows.add(row);
        }
        return rows;
    }

    private static List<TrendPoint> makeTrend(Set<Id> cycleIds) {
        Date firstMonth = Date.today().toStartOfMonth().addMonths(-11);
        DateTime firstMonthDateTime = DateTime.newInstance(
            firstMonth, Time.newInstance(0, 0, 0, 0)
        );
        Map<String, Decimal> amounts = new Map<String, Decimal>();
        if (cycleIds != null && !cycleIds.isEmpty()) {
            for (AggregateResult row : [
                SELECT CALENDAR_YEAR(Paid_Date__c) yearNumber,
                       CALENDAR_MONTH(Paid_Date__c) monthNumber,
                       SUM(Amount_Paid__c) collectedAmount
                FROM Contribution__c
                WHERE Savings_Cycle__c IN :cycleIds
                  AND Paid_Date__c >= :firstMonth
                  AND Status__c != 'Waived'
                WITH SYSTEM_MODE
                GROUP BY CALENDAR_YEAR(Paid_Date__c), CALENDAR_MONTH(Paid_Date__c)
            ]) {
                String key = String.valueOf(row.get('yearNumber')) + '-' +
                    String.valueOf(row.get('monthNumber'));
                amounts.put(key, nz((Decimal)row.get('collectedAmount')));
            }
            for (AggregateResult row : [
                SELECT CALENDAR_YEAR(CreatedDate) yearNumber,
                       CALENDAR_MONTH(CreatedDate) monthNumber,
                       SUM(Amount__c) reversedAmount
                FROM Ledger_Entry__c
                WHERE Contribution__r.Savings_Cycle__c IN :cycleIds
                  AND Contribution__c != null
                  AND Category__c = 'Reversal'
                  AND CreatedDate >= :firstMonthDateTime
                WITH SYSTEM_MODE
                GROUP BY CALENDAR_YEAR(CreatedDate), CALENDAR_MONTH(CreatedDate)
            ]) {
                String key = String.valueOf(row.get('yearNumber')) + '-' +
                    String.valueOf(row.get('monthNumber'));
                amounts.put(key,
                    nz(amounts.get(key)) - nz((Decimal)row.get('reversedAmount')));
            }

            List<Contribution__c> legacyPaidContributions = [
                SELECT Id, Savings_Cycle__c
                FROM Contribution__c
                WHERE Savings_Cycle__c IN :cycleIds
                  AND Paid_Date__c != null
                  AND Amount_Paid__c > 0
                  AND Status__c != 'Waived'
                WITH SYSTEM_MODE
            ];
            Map<Id, Id> legacyOriginals =
                findLegacyOriginalEntryContributions(legacyPaidContributions);
            if (!legacyOriginals.isEmpty()) {
                for (AggregateResult row : [
                    SELECT CALENDAR_YEAR(CreatedDate) yearNumber,
                           CALENDAR_MONTH(CreatedDate) monthNumber,
                           SUM(Amount__c) reversedAmount
                    FROM Ledger_Entry__c
                    WHERE Reversal_Of__c IN :legacyOriginals.keySet()
                      AND Category__c = 'Reversal'
                      AND Contribution__c = null
                      AND CreatedDate >= :firstMonthDateTime
                    WITH SYSTEM_MODE
                    GROUP BY CALENDAR_YEAR(CreatedDate), CALENDAR_MONTH(CreatedDate)
                ]) {
                    String key = String.valueOf(row.get('yearNumber')) + '-' +
                        String.valueOf(row.get('monthNumber'));
                    amounts.put(key,
                        nz(amounts.get(key)) - nz((Decimal)row.get('reversedAmount')));
                }
            }
        }

        List<TrendPoint> result = new List<TrendPoint>();
        for (Integer i = 0; i < 12; i++) {
            Date monthStart = firstMonth.addMonths(i);
            TrendPoint point = new TrendPoint();
            point.yearNumber = monthStart.year();
            point.monthNumber = monthStart.month();
            point.label = monthLabel(monthStart);
            point.collected = amounts.get(
                String.valueOf(monthStart.year()) + '-' + String.valueOf(monthStart.month())
            );
            if (point.collected == null) point.collected = 0;
            result.add(point);
        }
        return result;
    }

    private static List<TrendPoint> emptyTrend() {
        return makeTrend(new Set<Id>());
    }

    private static String monthLabel(Date monthStart) {
        List<String> monthNames = new List<String>{
            'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
            'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
        };
        return monthNames[monthStart.month() - 1] + ' ' + String.valueOf(monthStart.year());
    }

    private static Integer countContributions(Set<Id> cycleIds, String statusFilter) {
        if (cycleIds.isEmpty()) return 0;
        String statusClause = statusFilter == 'All'
            ? '' : ' AND Status__c = \'' + String.escapeSingleQuotes(statusFilter) + '\'';
        String queryText = 'SELECT COUNT() FROM Contribution__c ' +
            'WHERE Savings_Cycle__c IN :cycleIds' + statusClause + ' WITH SYSTEM_MODE';
        return (Integer)Database.countQuery(queryText);
    }

    private static Integer countPaymentContributions(Set<Id> cycleIds) {
        if (cycleIds.isEmpty()) return 0;
        return [
            SELECT COUNT()
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Amount_Paid__c > 0
              AND Paid_Date__c != null
              AND Status__c != 'Waived'
            WITH SYSTEM_MODE
        ];
    }

    private static String normalizeContributionStatus(String requestedStatus) {
        if (String.isBlank(requestedStatus) || requestedStatus == 'All') return 'All';
        if (!new Set<String>{'Pending', 'Paid', 'Late', 'Waived'}.contains(requestedStatus)) {
            throw handled('Choose a supported contribution status.');
        }
        return requestedStatus;
    }

    private static Integer safePage(Integer requestedPage, Integer pageSize) {
        if (requestedPage == null || requestedPage < 0) return 0;
        // SOQL OFFSET supports values up to 2,000.
        Integer maximumPage = 2000 / pageSize;
        return Math.min(requestedPage, maximumPage);
    }

    private static Integer safePageSize(Integer requestedSize) {
        if (requestedSize == null || requestedSize <= 0) return DEFAULT_PAGE_SIZE;
        return Math.min(requestedSize, MAX_PAGE_SIZE);
    }

    private static Decimal percentage(Decimal numerator, Decimal denominator) {
        if (denominator == null || denominator <= 0) return 0;
        return (nz(numerator) * 100) / denominator;
    }

    private static Decimal nz(Decimal value) { return value == null ? 0 : value; }

    private static AuraHandledException handled(String message) {
        return new AuraHandledException(message);
    }
}
