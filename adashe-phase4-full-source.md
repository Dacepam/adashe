# Phase 4 initial Codex source snapshot

This bundle preserves Codex's initial Phase 4 checkpoint as of commit `e035ea976e733e70446adb149e9966c7a8eedfb4`. It is a historical review reference, not the current implementation. The authoritative, subsequently hardened source is in the repository files on branch `phase-4-chairman-dashboard-hardening`.

## `force-app/main/default/classes/ChairmanDashboardService.cls`

```apex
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
        @AuraEnabled public GroupSummary group { get; set; }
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
        @AuraEnabled public Id contributionId { get; set; }
        @AuraEnabled public String contributionNumber { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public Date paidDate { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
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
        requireDashboardReadAccess();
        Boolean platformAdmin = FeatureManagement.checkPermission('Adashe_Platform_Admin');
        List<Savings_Group__c> groups;
        if (platformAdmin) {
            groups = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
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
        Map<Id, Set<Id>> activeMembersByGroup = new Map<Id, Set<Id>>();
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
            activeMembersByGroup.put(groupRecord.Id, new Set<Id>());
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
        Map<Id, Id> groupByCycleId = new Map<Id, Id>();
        for (Savings_Cycle__c cycle : cycles) {
            cycleIds.add(cycle.Id);
            groupByCycleId.put(cycle.Id, cycle.Savings_Group__c);
            if (cycle.Status__c == 'Active') {
                summaries.get(cycle.Savings_Group__c).activeCycleCount++;
                result.activeCycleCount++;
            }
        }

        for (Membership__c membership : [
            SELECT Member__c, Savings_Group__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH SYSTEM_MODE
        ]) {
            activeMembersByGroup.get(membership.Savings_Group__c).add(membership.Member__c);
        }
        Set<Id> allActiveMemberIds = new Set<Id>();
        for (Id groupId : activeMembersByGroup.keySet()) {
            summaries.get(groupId).memberCount = activeMembersByGroup.get(groupId).size();
            allActiveMemberIds.addAll(activeMembersByGroup.get(groupId));
        }
        result.memberCount = allActiveMemberIds.size();

        List<Contribution__c> contributions = getContributionFacts(cycleIds);
        Set<Id> reversedContributionIds = findReversedContributionIds(contributions);
        Map<Id, Totals> totalsByGroup = accumulateContributionTotals(
            contributions, groupByCycleId, reversedContributionIds
        );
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
        result.trend = makeTrend(contributions, reversedContributionIds);
        return result;
    }

    public static GroupDashboard getGroupDashboard(Id groupId) {
        Savings_Group__c groupRecord = authorizeAndGetGroup(groupId);
        Set<Id> groupIds = new Set<Id>{ groupRecord.Id };
        List<Savings_Cycle__c> cycles = getCyclesForGroups(groupIds);
        Set<Id> cycleIds = new Set<Id>();
        Map<Id, Id> groupByCycleId = new Map<Id, Id>();
        for (Savings_Cycle__c cycle : cycles) {
            cycleIds.add(cycle.Id);
            groupByCycleId.put(cycle.Id, groupRecord.Id);
        }
        List<Contribution__c> contributions = getContributionFacts(cycleIds);
        Set<Id> reversed = findReversedContributionIds(contributions);
        Totals totals = accumulateContributionTotals(contributions, groupByCycleId, reversed).get(groupRecord.Id);
        if (totals == null) totals = new Totals();

        GroupDashboard result = new GroupDashboard();
        result.group = makeGroupSummary(groupRecord, cycles, totals);
        result.financials = makeFinancialSummary(cycles, totals);
        result.trend = makeTrend(contributions, reversed);
        result.cycles = makeCycleRows(cycles, contributions, reversed);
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
        Set<Id> reversed = findReversedContributionIds(records);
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
            row.status = reversed.contains(contribution.Id)
                ? 'Reversed payment' : contribution.Status__c;
            result.rows.add(row);
        }
        return result;
    }

    public static PaymentPage getPayments(Id groupId, Integer requestedPage, Integer requestedSize) {
        authorizeAndGetGroup(groupId);
        Integer pageSize = safePageSize(requestedSize);
        Integer pageNumber = safePage(requestedPage, pageSize);
        Integer rowOffset = pageNumber * pageSize;
        Set<Id> cycleIds = cycleIdsForGroup(groupId);
        PaymentPage result = new PaymentPage();
        result.rows = new List<PaymentRow>();
        result.pageNumber = pageNumber;
        result.pageSize = pageSize;
        result.totalRows = countPaymentContributions(cycleIds);
        if (cycleIds.isEmpty()) return result;

        List<Contribution__c> records = [
            SELECT Id, Name, Membership__r.Member__r.Name,
                   Savings_Cycle__r.Name, Paid_Date__c, Amount_Paid__c,
                   Status__c
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Amount_Paid__c > 0
              AND Paid_Date__c != null
              AND Status__c != 'Waived'
            WITH SYSTEM_MODE
            ORDER BY Paid_Date__c DESC, Id DESC
            LIMIT :pageSize OFFSET :rowOffset
        ];
        Set<Id> reversed = findReversedContributionIds(records);
        for (Contribution__c contribution : records) {
            PaymentRow row = new PaymentRow();
            row.contributionId = contribution.Id;
            row.contributionNumber = contribution.Name;
            row.memberName = contribution.Membership__r == null || contribution.Membership__r.Member__r == null
                ? 'Member unavailable' : contribution.Membership__r.Member__r.Name;
            row.cycleName = contribution.Savings_Cycle__r.Name;
            row.paidDate = contribution.Paid_Date__c;
            row.amount = recordedPaidAmount(contribution, reversed);
            row.status = reversed.contains(contribution.Id)
                ? 'Reversed payment' : contribution.Status__c;
            result.rows.add(row);
        }
        return result;
    }

    private static Savings_Group__c authorizeAndGetGroup(Id groupId) {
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

    private static List<Contribution__c> getContributionFacts(Set<Id> cycleIds) {
        if (cycleIds.isEmpty()) return new List<Contribution__c>();
        return [
            SELECT Id, Savings_Cycle__c, Status__c, Amount_Due__c,
                   Amount_Paid__c, Due_Date__c, Paid_Date__c
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
            WITH SYSTEM_MODE
        ];
    }

    private static Map<Id, Totals> accumulateContributionTotals(
        List<Contribution__c> contributions,
        Map<Id, Id> groupByCycleId,
        Set<Id> reversed
    ) {
        Map<Id, Totals> result = new Map<Id, Totals>();
        for (Contribution__c contribution : contributions) {
            Id groupId = groupByCycleId.get(contribution.Savings_Cycle__c);
            if (groupId == null) continue;
            if (!result.containsKey(groupId)) result.put(groupId, new Totals());
            if (contribution.Status__c == 'Waived') continue;
            Totals totals = result.get(groupId);
            Decimal due = nz(contribution.Amount_Due__c);
            Decimal paid = recordedPaidAmount(contribution, reversed);
            totals.due += due;
            totals.collected += paid;
            totals.outstanding += Math.max(due - paid, 0);
            if (contribution.Status__c == 'Pending' || contribution.Status__c == 'Late' ||
                reversed.contains(contribution.Id)) totals.pendingCount++;
        }
        return result;
    }

    private static Set<Id> findReversedContributionIds(List<Contribution__c> contributions) {
        Set<Id> result = new Set<Id>();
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
            SELECT Reversal_Of__c
            FROM Ledger_Entry__c
            WHERE Reversal_Of__c IN :originalEntryToContribution.keySet()
              AND Category__c = 'Reversal'
            WITH SYSTEM_MODE
        ]) {
            Id contributionId = originalEntryToContribution.get(reversal.Reversal_Of__c);
            if (contributionId != null) result.add(contributionId);
        }
        return result;
    }

    private static Decimal recordedPaidAmount(
        Contribution__c contribution, Set<Id> reversed
    ) {
        if (reversed.contains(contribution.Id) || contribution.Paid_Date__c == null) return 0;
        return nz(contribution.Amount_Paid__c);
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
        Set<Id> memberIds = new Set<Id>();
        for (Membership__c membership : [
            SELECT Member__c FROM Membership__c
            WHERE Savings_Group__c = :groupId AND Status__c = 'Active'
            WITH SYSTEM_MODE
        ]) memberIds.add(membership.Member__c);
        return memberIds.size();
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
        result.payoutsReversed = 0;
        Set<Id> cycleIds = new Set<Id>();
        for (Savings_Cycle__c cycle : cycles) cycleIds.add(cycle.Id);
        if (cycleIds.isEmpty()) return result;
        for (Payout__c payout : [
            SELECT Status__c, Total__c
            FROM Payout__c
            WHERE Savings_Cycle__c IN :cycleIds
            WITH SYSTEM_MODE
        ]) {
            if (payout.Status__c == 'Paid') result.payoutsPaid += nz(payout.Total__c);
            else if (payout.Status__c == 'Pending') result.payoutsPending += nz(payout.Total__c);
            else if (payout.Status__c == 'Reversed') result.payoutsReversed += nz(payout.Total__c);
        }
        return result;
    }

    private static List<CycleRow> makeCycleRows(
        List<Savings_Cycle__c> cycles, List<Contribution__c> contributions,
        Set<Id> reversed
    ) {
        Map<Id, Totals> byCycle = new Map<Id, Totals>();
        for (Contribution__c contribution : contributions) {
            if (contribution.Status__c == 'Waived') continue;
            if (!byCycle.containsKey(contribution.Savings_Cycle__c)) byCycle.put(contribution.Savings_Cycle__c, new Totals());
            Totals totals = byCycle.get(contribution.Savings_Cycle__c);
            Decimal due = nz(contribution.Amount_Due__c);
            Decimal paid = recordedPaidAmount(contribution, reversed);
            totals.due += due;
            totals.collected += paid;
            totals.outstanding += Math.max(due - paid, 0);
        }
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
            Totals totals = byCycle.get(cycle.Id);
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

    private static List<TrendPoint> makeTrend(
        List<Contribution__c> contributions, Set<Id> reversed
    ) {
        Date firstMonth = Date.today().toStartOfMonth().addMonths(-11);
        Map<String, Decimal> amounts = new Map<String, Decimal>();
        for (Contribution__c contribution : contributions) {
            if (contribution.Status__c == 'Waived' || contribution.Paid_Date__c == null ||
                recordedPaidAmount(contribution, reversed) <= 0 ||
                contribution.Paid_Date__c < firstMonth) continue;
            Date paidMonth = contribution.Paid_Date__c.toStartOfMonth();
            String key = String.valueOf(paidMonth.year()) + '-' + String.valueOf(paidMonth.month());
            amounts.put(key, nz(amounts.get(key)) + recordedPaidAmount(contribution, reversed));
        }
        List<TrendPoint> result = new List<TrendPoint>();
        for (Integer i = 0; i < 12; i++) {
            Date monthStart = firstMonth.addMonths(i);
            TrendPoint point = new TrendPoint();
            point.yearNumber = monthStart.year();
            point.monthNumber = monthStart.month();
            point.label = monthLabel(monthStart);
            point.collected = amounts.get(String.valueOf(monthStart.year()) + '-' + String.valueOf(monthStart.month()));
            if (point.collected == null) point.collected = 0;
            result.add(point);
        }
        return result;
    }

    private static List<TrendPoint> emptyTrend() {
        return makeTrend(new List<Contribution__c>(), new Set<Id>());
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

```

## `force-app/main/default/classes/ChairmanDashboardService.cls-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<ApexClass xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>68.0</apiVersion>
    <status>Active</status>
</ApexClass>

```

## `force-app/main/default/classes/ChairmanDashboardServiceTest.cls`

```apex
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
        System.runAs(chairman) {
            Savings_Group__c groupRecord = new Savings_Group__c(
                Name = 'Chairman Dashboard Group', Group_Type__c = 'Savings With Interest',
                Status__c = 'Active', Contribution_Amount__c = 5000,
                Frequency__c = 'Monthly', Admin__c = chairman.Id
            );
            insert groupRecord;
            Savings_Cycle__c cycle = new Savings_Cycle__c(
                Name = 'Chairman Dashboard Cycle', Savings_Group__c = groupRecord.Id,
                Start_Date__c = Date.today(), End_Date__c = Date.today().addMonths(1),
                Interest_Period_End__c = Date.today().addMonths(1),
                Interest_Rate__c = 10, Interest_Type__c = 'Simple', Status__c = 'Active'
            );
            insert cycle;
            Member__c memberRecord = new Member__c(Name = 'Chairman Dashboard Member');
            insert memberRecord;
            Membership__c membership = new Membership__c(
                Member__c = memberRecord.Id, Savings_Group__c = groupRecord.Id,
                Status__c = 'Active', Join_Date__c = Date.today(), Rate_Snapshot__c = 10
            );
            insert membership;
            Contribution__c scheduled = [
                SELECT Id FROM Contribution__c
                WHERE Savings_Cycle__c = :cycle.Id AND Membership__c = :membership.Id
                LIMIT 1
            ];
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
            try { ChairmanDashboardService.getGroupDashboard(groupId); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getMembers(groupId, 0, 25); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getContributions(groupId, 'All', 0, 25); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getPayments(groupId, 0, 25); }
            catch (Exception error) { denials++; }
            System.assertEquals(4, denials,
                'Every group detail endpoint must reject users who are not the assigned chairman.');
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
            insert new Membership__c(
                Member__c = memberRecord.Id, Savings_Group__c = secondGroup.Id,
                Status__c = 'Active', Join_Date__c = Date.today(), Rate_Snapshot__c = 0
            );

            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            System.assertEquals(2, overview.groupCount);
            System.assertEquals(1, overview.memberCount,
                'The same person in two administered groups must count once in the portfolio KPI.');
        }
    }

    @IsTest
    static void chairmanWithoutGroupsGetsAnEmptyOverview() {
        User unrelatedUser = createPortalUser('nogroups');
        System.runAs(unrelatedUser) {
            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            System.assertEquals(0, overview.groupCount);
            System.assertEquals(0, overview.memberCount);
            System.assertEquals(0, overview.totalCollected);
            System.assertEquals(12, overview.trend.size());
        }
    }

    @IsTest
    static void platformAdminCanReadGroupsTheyDoNotAdminister() {
        User platformUser = createPortalUser('platform');
        grantPlatformAdmin(platformUser);
        System.runAs(platformUser) {
            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            System.assertEquals(true, overview.isPlatformAdmin);
            System.assertEquals(1, overview.groupCount);
            System.assertEquals(1,
                ChairmanDashboardService.getGroupDashboard(dashboardGroupId()).cycles.size());
        }
    }
}

```

## `force-app/main/default/classes/ChairmanDashboardServiceTest.cls-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<ApexClass xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>68.0</apiVersion>
    <status>Active</status>
</ApexClass>

```

## `force-app/main/default/classes/MembershipSharingService.cls`

```apex
public without sharing class MembershipSharingService {
    public static void syncGroups(Set<Id> groupIds) {
        if (groupIds == null || groupIds.isEmpty()) return;

        Map<String, Savings_Group__Share> memberShares =
            new Map<String, Savings_Group__Share>();

        for (Membership__c m : [
            SELECT Savings_Group__c, Member__r.User__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
              AND Member__r.User__c != null
        ]) {
            String key = String.valueOf(m.Savings_Group__c) + ':' +
                String.valueOf(m.Member__r.User__c);
            if (!memberShares.containsKey(key)) {
                memberShares.put(key, new Savings_Group__Share(
                    ParentId = m.Savings_Group__c,
                    UserOrGroupId = m.Member__r.User__c,
                    AccessLevel = 'Read',
                    RowCause = Schema.Savings_Group__Share.RowCause.Group_Membership_Access__c
                ));
            }
        }
        reconcileGroupShares(groupIds, 'Group_Membership_Access__c',
            memberShares, 'Read');

        Map<String, Savings_Group__Share> adminShares =
            new Map<String, Savings_Group__Share>();
        for (Savings_Group__c g : [
            SELECT Id, Admin__c, OwnerId FROM Savings_Group__c
            WHERE Id IN :groupIds AND Admin__c != null
        ]) {
            if (g.Admin__c == g.OwnerId) continue;
            String key = String.valueOf(g.Id) + ':' + String.valueOf(g.Admin__c);
            adminShares.put(key, new Savings_Group__Share(
                ParentId = g.Id,
                UserOrGroupId = g.Admin__c,
                AccessLevel = 'Edit',
                RowCause = Schema.Savings_Group__Share.RowCause.Group_Admin_Access__c
            ));
        }
        reconcileGroupShares(groupIds, 'Group_Admin_Access__c',
            adminShares, 'Edit');

        Set<Id> affectedMemberIds = new Set<Id>();
        for (Membership__c membership : [
            SELECT Member__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
        ]) {
            affectedMemberIds.add(membership.Member__c);
        }
        syncChairmanMemberSharesForMembers(affectedMemberIds);
    }

    private static void reconcileGroupShares(
        Set<Id> groupIds, String rowCause,
        Map<String, Savings_Group__Share> desired, String accessLevel
    ) {
        List<Savings_Group__Share> toDelete = new List<Savings_Group__Share>();
        List<Savings_Group__Share> toUpdate = new List<Savings_Group__Share>();
        for (Savings_Group__Share existing : [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId IN :groupIds AND RowCause = :rowCause
        ]) {
            String key = String.valueOf(existing.ParentId) + ':' +
                String.valueOf(existing.UserOrGroupId);
            if (!desired.containsKey(key)) {
                toDelete.add(existing);
            } else {
                desired.remove(key);
                if (existing.AccessLevel != accessLevel) {
                    existing.AccessLevel = accessLevel;
                    toUpdate.add(existing);
                }
            }
        }
        if (!toDelete.isEmpty()) delete toDelete;
        if (!toUpdate.isEmpty()) update toUpdate;
        if (!desired.isEmpty()) insert desired.values();
    }

    public static void syncMemberShares(Set<Id> memberIds) {
        if (memberIds == null || memberIds.isEmpty()) return;
        Map<String, Member__Share> desired = new Map<String, Member__Share>();
        for (Member__c m : [
            SELECT Id, User__c, OwnerId FROM Member__c
            WHERE Id IN :memberIds AND User__c != null
        ]) {
            if (m.User__c == m.OwnerId) continue;
            String key = String.valueOf(m.Id) + ':' + String.valueOf(m.User__c);
            desired.put(key, new Member__Share(
                ParentId = m.Id,
                UserOrGroupId = m.User__c,
                AccessLevel = 'Read',
                RowCause = Schema.Member__Share.RowCause.Portal_Member_Access__c
            ));
        }
        List<Member__Share> toDelete = new List<Member__Share>();
        for (Member__Share existing : [
            SELECT Id, ParentId, UserOrGroupId FROM Member__Share
            WHERE ParentId IN :memberIds AND RowCause = 'Portal_Member_Access__c'
        ]) {
            String key = String.valueOf(existing.ParentId) + ':' +
                String.valueOf(existing.UserOrGroupId);
            if (desired.containsKey(key)) desired.remove(key);
            else toDelete.add(existing);
        }
        if (!toDelete.isEmpty()) delete toDelete;
        if (!desired.isEmpty()) insert desired.values();
    }

    public static void syncGroupsForMembers(Set<Id> memberIds) {
        if (memberIds == null || memberIds.isEmpty()) return;
        syncMemberShares(memberIds);
        Set<Id> groupIds = new Set<Id>();
        for (Membership__c m : [
            SELECT Savings_Group__c FROM Membership__c WHERE Member__c IN :memberIds
        ]) groupIds.add(m.Savings_Group__c);
        syncGroups(groupIds);
        syncChairmanMemberSharesForMembers(memberIds);
    }

    public static void syncChairmanMemberSharesForMembers(Set<Id> memberIds) {
        if (memberIds == null || memberIds.isEmpty()) return;

        Map<String, Member__Share> desired = new Map<String, Member__Share>();
        for (Membership__c membership : [
            SELECT Member__c, Member__r.OwnerId, Savings_Group__c,
                   Savings_Group__r.Admin__c
            FROM Membership__c
            WHERE Member__c IN :memberIds
              AND Status__c = 'Active'
              AND Savings_Group__r.Admin__c != null
        ]) {
            Id chairmanId = membership.Savings_Group__r.Admin__c;
            if (chairmanId == membership.Member__r.OwnerId) continue;
            String key = String.valueOf(membership.Member__c) + ':' +
                String.valueOf(chairmanId);
            if (!desired.containsKey(key)) {
                desired.put(key, new Member__Share(
                    ParentId = membership.Member__c,
                    UserOrGroupId = chairmanId,
                    AccessLevel = 'Read',
                    RowCause = Schema.Member__Share.RowCause.Group_Chairman_Access__c
                ));
            }
        }

        List<Member__Share> existingShares = [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel
            FROM Member__Share
            WHERE ParentId IN :memberIds
              AND RowCause = 'Group_Chairman_Access__c'
        ];
        List<Member__Share> toDelete = new List<Member__Share>();
        List<Member__Share> toUpdate = new List<Member__Share>();
        for (Member__Share existing : existingShares) {
            String key = String.valueOf(existing.ParentId) + ':' +
                String.valueOf(existing.UserOrGroupId);
            if (!desired.containsKey(key)) {
                toDelete.add(existing);
            } else {
                desired.remove(key);
                if (existing.AccessLevel != 'Read') {
                    existing.AccessLevel = 'Read';
                    toUpdate.add(existing);
                }
            }
        }
        if (!toDelete.isEmpty()) delete toDelete;
        if (!toUpdate.isEmpty()) update toUpdate;
        if (!desired.isEmpty()) insert desired.values();
    }
}

```

## `force-app/main/default/classes/MembershipSharingServiceCoverageTest.cls`

```apex
@IsTest
private class MembershipSharingServiceCoverageTest {

    private static User createTestUser(String prefix) {
        Profile profileRecord = [
            SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
        ];

        String uniqueValue = prefix + '.' + System.now().getTime()
            + '.' + Crypto.getRandomInteger() + '@adashe.test';

        User newUser = new User(
            Alias = 'adshusr',
            Email = uniqueValue,
            EmailEncodingKey = 'UTF-8',
            LastName = prefix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = profileRecord.Id,
            Username = uniqueValue
        );
        insert newUser;
        return newUser;
    }

    private static Savings_Group__c createGroup(String groupName, Id adminId) {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = groupName,
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = adminId
        );
        insert groupRecord;
        return groupRecord;
    }

    private static Boolean hasGroupShare(Id groupId, Id userId, String reason) {
        return [
            SELECT COUNT()
            FROM Savings_Group__Share
            WHERE ParentId = :groupId
              AND UserOrGroupId = :userId
              AND RowCause = :reason
        ] > 0;
    }

    private static Boolean hasMemberShare(Id memberId, Id userId) {
        return [
            SELECT COUNT()
            FROM Member__Share
            WHERE ParentId = :memberId
              AND UserOrGroupId = :userId
              AND RowCause = 'Portal_Member_Access__c'
        ] > 0;
    }

    private static Boolean hasChairmanMemberShare(Id memberId, Id userId) {
        return [
            SELECT COUNT()
            FROM Member__Share
            WHERE ParentId = :memberId
              AND UserOrGroupId = :userId
              AND RowCause = 'Group_Chairman_Access__c'
        ] > 0;
    }

    @IsTest
    static void handlesNullAndEmptyInputs() {
        Test.startTest();
        MembershipSharingService.syncGroups(null);
        MembershipSharingService.syncGroups(new Set<Id>());
        MembershipSharingService.syncMemberShares(null);
        MembershipSharingService.syncMemberShares(new Set<Id>());
        MembershipSharingService.syncGroupsForMembers(null);
        MembershipSharingService.syncGroupsForMembers(new Set<Id>());
        Test.stopTest();

        System.assert(true, 'Null and empty inputs should be safe no-ops.');
    }

    @IsTest
    static void createsAndRevokesMemberAndAdminShares() {
        User memberUser = createTestUser('share.member');
        User adminUser = createTestUser('share.admin');

        Savings_Group__c groupRecord =
            createGroup('Sharing Coverage Group', adminUser.Id);

        Member__c member = new Member__c(
            Name = 'Sharing Coverage Member',
            User__c = memberUser.Id
        );
        insert member;

        Membership__c membership = new Membership__c(
            Member__c = member.Id,
            Savings_Group__c = groupRecord.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert membership;

        Test.startTest();
        MembershipSharingService.syncGroupsForMembers(
            new Set<Id>{member.Id}
        );
        Test.stopTest();

        System.assert(
            hasGroupShare(
                groupRecord.Id,
                memberUser.Id,
                'Group_Membership_Access__c'
            ),
            'Active members should receive group read access.'
        );

        System.assert(
            hasGroupShare(
                groupRecord.Id,
                adminUser.Id,
                'Group_Admin_Access__c'
            ),
            'The group admin should receive group edit access.'
        );

        System.assert(
            hasMemberShare(member.Id, memberUser.Id),
            'A linked member should receive access to their Member record.'
        );
        System.assert(
            hasChairmanMemberShare(member.Id, adminUser.Id),
            'The group chairman should receive read access to the roster member record.'
        );

        // Verify that reconciliation restores the intended access levels.
        Savings_Group__Share memberShare = [
            SELECT Id, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :memberUser.Id
              AND RowCause = 'Group_Membership_Access__c'
            LIMIT 1
        ];
        memberShare.AccessLevel = 'Edit';
        update memberShare;

        Savings_Group__Share adminShare = [
            SELECT Id, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :adminUser.Id
              AND RowCause = 'Group_Admin_Access__c'
            LIMIT 1
        ];
        adminShare.AccessLevel = 'Read';
        update adminShare;

        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});

        memberShare = [
            SELECT AccessLevel FROM Savings_Group__Share WHERE Id = :memberShare.Id
        ];
        adminShare = [
            SELECT AccessLevel FROM Savings_Group__Share WHERE Id = :adminShare.Id
        ];

        System.assertEquals('Read', memberShare.AccessLevel);
        System.assertEquals('Edit', adminShare.AccessLevel);

        User replacementAdmin = createTestUser('share.newadmin');
        groupRecord.Admin__c = replacementAdmin.Id;
        update groupRecord;
        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});
        System.assertEquals(false, hasChairmanMemberShare(member.Id, adminUser.Id),
            'Changing the assigned chairman must revoke the prior chairman roster share.');
        System.assert(hasChairmanMemberShare(member.Id, replacementAdmin.Id),
            'The newly assigned chairman must receive roster read access.');

        // Leaving the group must revoke membership-based group access.
        membership.Status__c = 'Left';
        update membership;
        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});

        System.assertEquals(
            false,
            hasGroupShare(
                groupRecord.Id,
                memberUser.Id,
                'Group_Membership_Access__c'
            )
        );
        System.assertEquals(false, hasChairmanMemberShare(member.Id, replacementAdmin.Id),
            'Ending the membership must revoke the chairman roster share.');

        // Removing the admin must revoke the admin share.
        groupRecord.Admin__c = null;
        update groupRecord;
        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});

        System.assertEquals(
            false,
            hasGroupShare(
                groupRecord.Id,
                adminUser.Id,
                'Group_Admin_Access__c'
            )
        );

        // Unlinking the member must revoke the Member record share.
        member.User__c = null;
        update member;
        MembershipSharingService.syncMemberShares(new Set<Id>{member.Id});

        System.assertEquals(false, hasMemberShare(member.Id, memberUser.Id));
    }

    @IsTest
    static void ownerDoesNotReceiveRedundantAdminShare() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Owner Admin Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;

        Test.startTest();
        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});
        Test.stopTest();

        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Savings_Group__Share
                WHERE ParentId = :groupRecord.Id
                  AND UserOrGroupId = :UserInfo.getUserId()
                  AND RowCause = 'Group_Admin_Access__c'
            ]
        );
    }
}

```

## `force-app/main/default/classes/PortalDashboardController.cls`

```apex
public with sharing class PortalDashboardController {

    public class MemberDashboard {
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public Integer groupCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer upcomingPayoutCount { get; set; }
        @AuraEnabled public Integer outstandingContributionCount { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal totalPaid { get; set; }
        @AuraEnabled public Decimal outstandingAmount { get; set; }
        @AuraEnabled public List<GroupRow> groups { get; set; }
        @AuraEnabled public List<CycleRow> cycles { get; set; }
        @AuraEnabled public List<RotationRow> upcomingPayouts { get; set; }
    }

    public class GroupRow {
        @AuraEnabled public Id membershipId { get; set; }
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String groupType { get; set; }
        @AuraEnabled public String membershipStatus { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String frequency { get; set; }
    }

    public class CycleRow {
        @AuraEnabled public Id cycleId { get; set; }
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public Date startDate { get; set; }
        @AuraEnabled public Date endDate { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String interestType { get; set; }
        @AuraEnabled public Decimal interestRate { get; set; }
    }

    public class RotationRow {
        @AuraEnabled public Id slotId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public Integer position { get; set; }
        @AuraEnabled public Date payoutDate { get; set; }
    }

    public class AdminDashboard {
        @AuraEnabled public Integer groupCount { get; set; }
        @AuraEnabled public Integer activeGroupCount { get; set; }
        @AuraEnabled public Integer memberCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer pendingContributionCount { get; set; }
        @AuraEnabled public Decimal outstandingContributionAmount { get; set; }
        @AuraEnabled public Boolean isPlatformAdmin { get; set; }
        @AuraEnabled public List<AdminGroupRow> groups { get; set; }
    }

    public class AdminGroupRow {
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String groupType { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String frequency { get; set; }
        @AuraEnabled public Integer memberCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer pendingContributionCount { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static MemberDashboard getMemberDashboard() {
        List<Member__c> members = [
            SELECT Id, Name
            FROM Member__c
            WHERE User__c = :UserInfo.getUserId()
            WITH USER_MODE
            LIMIT 1
        ];

        if (members.isEmpty()) {
            throw new AuraHandledException(
                'Your Salesforce user is not linked to an Adashe member record. Please contact your group administrator.'
            );
        }

        Member__c member = members[0];

        MemberDashboard result = new MemberDashboard();
        result.memberName = member.Name;
        result.groupCount = 0;
        result.activeCycleCount = 0;
        result.upcomingPayoutCount = 0;
        result.outstandingContributionCount = 0;
        result.totalDue = 0;
        result.totalPaid = 0;
        result.outstandingAmount = 0;
        result.groups = new List<GroupRow>();
        result.cycles = new List<CycleRow>();
        result.upcomingPayouts = new List<RotationRow>();

        List<Membership__c> memberships = [
            SELECT Id, Status__c, Savings_Group__c,
                   Savings_Group__r.Name,
                   Savings_Group__r.Group_Type__c,
                   Savings_Group__r.Contribution_Amount__c,
                   Savings_Group__r.Frequency__c
            FROM Membership__c
            WHERE Member__c = :member.Id
              AND Status__c = 'Active'
            WITH USER_MODE
            ORDER BY Savings_Group__r.Name
        ];

        Set<Id> membershipIds = new Set<Id>();
        Set<Id> groupIds = new Set<Id>();

        for (Membership__c membership : memberships) {
            membershipIds.add(membership.Id);
            groupIds.add(membership.Savings_Group__c);

            GroupRow row = new GroupRow();
            row.membershipId = membership.Id;
            row.groupId = membership.Savings_Group__c;
            row.groupName = membership.Savings_Group__r.Name;
            row.groupType = membership.Savings_Group__r.Group_Type__c;
            row.membershipStatus = membership.Status__c;
            row.contributionAmount = membership.Savings_Group__r.Contribution_Amount__c;
            row.frequency = membership.Savings_Group__r.Frequency__c;
            result.groups.add(row);
        }

        result.groupCount = result.groups.size();

        if (groupIds.isEmpty()) {
            return result;
        }

        List<Savings_Cycle__c> activeCycles = [
            SELECT Id, Savings_Group__c, Savings_Group__r.Name,
                   Start_Date__c, End_Date__c, Status__c,
                   Interest_Type__c, Interest_Rate__c
            FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH SYSTEM_MODE
            ORDER BY Start_Date__c DESC
        ];

        for (Savings_Cycle__c cycle : activeCycles) {
            CycleRow row = new CycleRow();
            row.cycleId = cycle.Id;
            row.groupId = cycle.Savings_Group__c;
            row.groupName = cycle.Savings_Group__r.Name;
            row.startDate = cycle.Start_Date__c;
            row.endDate = cycle.End_Date__c;
            row.status = cycle.Status__c;
            row.interestType = cycle.Interest_Type__c;
            row.interestRate = cycle.Interest_Rate__c;
            result.cycles.add(row);
        }

        result.activeCycleCount = result.cycles.size();

        if (!membershipIds.isEmpty()) {
            for (Contribution__c contribution : [
                SELECT Id, Amount_Due__c, Amount_Paid__c, Status__c
                FROM Contribution__c
                WHERE Membership__c IN :membershipIds
                WITH SYSTEM_MODE
            ]) {
                Decimal due = contribution.Amount_Due__c == null
                    ? 0 : contribution.Amount_Due__c;
                Decimal paid = contribution.Amount_Paid__c == null
                    ? 0 : contribution.Amount_Paid__c;

                result.totalDue += due;
                result.totalPaid += paid;

                if (contribution.Status__c == 'Pending' ||
                    contribution.Status__c == 'Late') {
                    result.outstandingContributionCount++;
                    result.outstandingAmount += Math.max(due - paid, 0);
                }
            }

            for (Rotation_Slot__c slot : [
                SELECT Id, Position__c, Payout_Date__c,
                       Savings_Cycle__r.Savings_Group__r.Name,
                       Membership__r.Member__r.Name
                FROM Rotation_Slot__c
                WHERE Membership__c IN :membershipIds
                  AND Payout_Date__c >= TODAY
                WITH USER_MODE
                ORDER BY Payout_Date__c ASC
                LIMIT 10
            ]) {
                RotationRow row = new RotationRow();
                row.slotId = slot.Id;
                row.groupName =
                    slot.Savings_Cycle__r.Savings_Group__r.Name;
                row.memberName = slot.Membership__r.Member__r.Name;
                row.position = slot.Position__c == null
                    ? null : slot.Position__c.intValue();
                row.payoutDate = slot.Payout_Date__c;
                result.upcomingPayouts.add(row);
            }
        }

        result.upcomingPayoutCount = result.upcomingPayouts.size();
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static AdminDashboard getAdminDashboard() {
        Boolean platformAdmin =
            FeatureManagement.checkPermission('Adashe_Platform_Admin');

        List<Savings_Group__c> groupRecords;

        if (platformAdmin) {
            groupRecords = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WITH USER_MODE
                ORDER BY Name
                LIMIT 200
            ];
        } else {
            groupRecords = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Admin__c = :UserInfo.getUserId()
                WITH USER_MODE
                ORDER BY Name
                LIMIT 200
            ];
        }

        AdminDashboard result = new AdminDashboard();
        result.isPlatformAdmin = platformAdmin;
        result.groupCount = groupRecords.size();
        result.activeGroupCount = 0;
        result.memberCount = 0;
        result.activeCycleCount = 0;
        result.pendingContributionCount = 0;
        result.outstandingContributionAmount = 0;
        result.groups = new List<AdminGroupRow>();

        Set<Id> groupIds = new Set<Id>();
        Map<Id, AdminGroupRow> rowsByGroup = new Map<Id, AdminGroupRow>();

        for (Savings_Group__c groupRecord : groupRecords) {
            groupIds.add(groupRecord.Id);

            AdminGroupRow row = new AdminGroupRow();
            row.groupId = groupRecord.Id;
            row.groupName = groupRecord.Name;
            row.groupType = groupRecord.Group_Type__c;
            row.status = groupRecord.Status__c;
            row.contributionAmount = groupRecord.Contribution_Amount__c;
            row.frequency = groupRecord.Frequency__c;
            row.memberCount = 0;
            row.activeCycleCount = 0;
            row.pendingContributionCount = 0;

            if (groupRecord.Status__c == 'Active') {
                result.activeGroupCount++;
            }

            rowsByGroup.put(groupRecord.Id, row);
            result.groups.add(row);
        }

        if (groupIds.isEmpty()) {
            return result;
        }

        for (Membership__c membership : [
            SELECT Id, Savings_Group__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH USER_MODE
        ]) {
            rowsByGroup.get(membership.Savings_Group__c).memberCount++;
        }

        result.memberCount = 0;
        for (AdminGroupRow row : result.groups) {
            result.memberCount += row.memberCount;
        }

        Set<Id> cycleIds = new Set<Id>();
        Map<Id, Id> cycleToGroup = new Map<Id, Id>();

        for (Savings_Cycle__c cycle : [
            SELECT Id, Savings_Group__c
            FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH USER_MODE
        ]) {
            cycleIds.add(cycle.Id);
            cycleToGroup.put(cycle.Id, cycle.Savings_Group__c);
            rowsByGroup.get(cycle.Savings_Group__c).activeCycleCount++;
            result.activeCycleCount++;
        }

        if (!cycleIds.isEmpty()) {
            for (Contribution__c contribution : [
                SELECT Id, Savings_Cycle__c, Amount_Due__c,
                       Amount_Paid__c, Status__c
                FROM Contribution__c
                WHERE Savings_Cycle__c IN :cycleIds
                  AND Status__c IN ('Pending', 'Late')
                WITH SYSTEM_MODE
            ]) {
                Decimal due = contribution.Amount_Due__c == null
                    ? 0 : contribution.Amount_Due__c;
                Decimal paid = contribution.Amount_Paid__c == null
                    ? 0 : contribution.Amount_Paid__c;

                result.pendingContributionCount++;
                Decimal outstanding = Math.max(due - paid, 0);
                result.outstandingContributionAmount += outstanding;

                Id groupId = cycleToGroup.get(contribution.Savings_Cycle__c);
                if (groupId != null && rowsByGroup.containsKey(groupId)) {
                    rowsByGroup.get(groupId).pendingContributionCount++;
                }
            }
        }

        return result;
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.Overview getChairmanOverview() {
        return ChairmanDashboardService.getOverview();
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.GroupDashboard getChairmanGroupDashboard(Id groupId) {
        return ChairmanDashboardService.getGroupDashboard(groupId);
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.MemberPage getChairmanMembers(
        Id groupId, Integer pageNumber, Integer pageSize
    ) {
        return ChairmanDashboardService.getMembers(groupId, pageNumber, pageSize);
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.ContributionPage getChairmanContributions(
        Id groupId, String status, Integer pageNumber, Integer pageSize
    ) {
        return ChairmanDashboardService.getContributions(groupId, status, pageNumber, pageSize);
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.PaymentPage getChairmanPayments(
        Id groupId, Integer pageNumber, Integer pageSize
    ) {
        return ChairmanDashboardService.getPayments(groupId, pageNumber, pageSize);
    }
}

```

## `force-app/main/default/triggers/MembershipTrigger.trigger`

```apex
trigger MembershipTrigger on Membership__c (
    before insert,
    before update,
    after insert,
    after update,
    after delete,
    after undelete
) {
    if (Trigger.isBefore) {
        MembershipActivationHandler.stampActivation(Trigger.new,
            Trigger.isUpdate ? Trigger.oldMap : null);
    }
    if (Trigger.isAfter && (Trigger.isInsert || Trigger.isUpdate)) {
        MembershipActivationHandler.scheduleActivated(Trigger.new,
            Trigger.isUpdate ? Trigger.oldMap : null);
    }
    Set<Id> affectedGroupIds = new Set<Id>();
    Set<Id> affectedMemberIds = new Set<Id>();

    if (Trigger.isInsert || Trigger.isUndelete) {
        for (Membership__c membership : Trigger.new) {
            affectedGroupIds.add(membership.Savings_Group__c);
            affectedMemberIds.add(membership.Member__c);
        }
    }

    if (Trigger.isUpdate) {
        for (Integer i = 0; i < Trigger.new.size(); i++) {
            Membership__c newMembership = Trigger.new[i];
            Membership__c oldMembership = Trigger.old[i];

            if (newMembership.Status__c != oldMembership.Status__c
                || newMembership.Member__c != oldMembership.Member__c
                || newMembership.Savings_Group__c != oldMembership.Savings_Group__c) {

                affectedGroupIds.add(newMembership.Savings_Group__c);
                affectedGroupIds.add(oldMembership.Savings_Group__c);
                affectedMemberIds.add(newMembership.Member__c);
                affectedMemberIds.add(oldMembership.Member__c);
            }
        }
    }

    if (Trigger.isDelete) {
        for (Membership__c membership : Trigger.old) {
            affectedGroupIds.add(membership.Savings_Group__c);
            affectedMemberIds.add(membership.Member__c);
        }
    }

    affectedGroupIds.remove(null);

    MembershipSharingService.syncGroups(affectedGroupIds);
    affectedMemberIds.remove(null);
    MembershipSharingService.syncChairmanMemberSharesForMembers(affectedMemberIds);
}

```

## `force-app/main/default/digitalExperiences/site/Adashe1/sfdc_cms__view/home/content.json`

```json
{
  "type" : "sfdc_cms__view",
  "title" : "Home",
  "contentBody" : {
    "component" : {
      "children" : [ {
        "children" : [ {
          "attributes" : {
            "backgroundImageConfig" : "",
            "backgroundImageOverlay" : "rgba(0,0,0,0)",
            "componentSpacerSize" : "",
            "layoutDirectionDesktop" : "row",
            "layoutDirectionMobile" : "column",
            "layoutDirectionTablet" : "column",
            "maxContentWidth" : "",
            "sectionColumnGutterWidth" : "",
            "sectionConfig" : "{\"UUID\":\"45929f0b-0b00-477e-ac08-dc4a2ea258a1\",\"columns\":[{\"UUID\":\"77af6e6d-87f8-4617-82c0-8b21421e6f0c\",\"columnName\":\"Column 1\",\"columnKey\":\"col1\",\"columnWidth\":\"12\",\"seedComponents\":null}]}",
            "sectionMinHeight" : "",
            "sectionVerticalAlign" : "flex-start"
          },
          "children" : [ {
            "children" : [ {
              "attributes" : {},
              "definition" : "c:adasheHome",
              "id" : "7c87ba9a-769d-4bd7-a382-05c9b9559d52",
              "type" : "component"
            } ],
            "id" : "77af6e6d-87f8-4617-82c0-8b21421e6f0c",
            "name" : "col1",
            "title" : "Column 1",
            "type" : "region"
          } ],
          "definition" : "community_layout:section",
          "id" : "45929f0b-0b00-477e-ac08-dc4a2ea258a1",
          "type" : "component"
        } ],
        "id" : "3cb3337a-ac5b-4ba7-8495-856cc2f454e5",
        "name" : "content",
        "title" : "Content",
        "type" : "region"
      }, {
        "children" : [ {
          "attributes" : {
            "customHeadTags" : "",
            "description" : "",
            "pageTitle" : "Home",
            "recordId" : "{!recordId}"
          },
          "definition" : "community_builder:seoAssistant",
          "id" : "e99589b1-8c92-4c60-9efc-9f1994b02bde",
          "type" : "component"
        } ],
        "id" : "8058c328-ee8a-4c6b-a9c1-9a498e0df146",
        "name" : "sfdcHiddenRegion",
        "title" : "sfdcHiddenRegion",
        "type" : "region"
      } ],
      "definition" : "community_layout:sldsFlexibleLayout",
      "id" : "b616f1c8-71f2-4a55-af11-3e83d185e1d1",
      "type" : "component"
    },
    "dataProviders" : [ ],
    "themeLayoutType" : "Inner",
    "viewType" : "home"
  },
  "urlName" : "home"
}

```

## `force-app/main/default/lwc/adasheHome/adasheHome.css`

```css
:host {
    display: block;
    color: #18382b;
}

.hero {
    position: relative;
    display: grid;
    min-height: 470px;
    grid-template-columns: 1.05fr 0.95fr;
    align-items: center;
    gap: 34px;
    overflow: hidden;
    padding: clamp(34px, 6vw, 76px);
    border: 1px solid #e6eee7;
    border-radius: 26px;
    background: linear-gradient(118deg, #ffffff 0%, #f7faf5 56%, #eaf3e8 100%);
}

.hero-copy {
    position: relative;
    z-index: 2;
    max-width: 590px;
}

.eyebrow,
.section-kicker {
    display: flex;
    align-items: center;
    gap: 9px;
    margin: 0 0 19px;
    color: #56806a;
    font-size: 10px;
    font-weight: 800;
    letter-spacing: 0.17em;
}

.eyebrow-dot {
    width: 7px;
    height: 7px;
    border-radius: 50%;
    background: #d5a84d;
    box-shadow: 0 0 0 4px #f7edda;
}

.hero h1 {
    margin: 0;
    color: #173c2b;
    font-family: Georgia, "Times New Roman", serif;
    font-size: clamp(42px, 5.5vw, 68px);
    font-weight: 500;
    letter-spacing: -0.045em;
    line-height: 1.04;
}

.hero h1 span {
    color: #168052;
    font-style: italic;
}

.hero-description {
    max-width: 490px;
    margin: 23px 0 27px;
    color: #64766b;
    font-size: 15px;
    line-height: 1.8;
}

.hero-actions {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 12px;
}

.primary-action,
.secondary-action {
    display: inline-flex;
    min-height: 48px;
    align-items: center;
    justify-content: center;
    gap: 22px;
    padding: 0 20px;
    border-radius: 10px;
    font-size: 13px;
    font-weight: 700;
    text-decoration: none;
    transition: transform 150ms ease, background 150ms ease;
}

.primary-action {
    background: #0f6848;
    color: #ffffff;
}

.primary-action:hover {
    transform: translateY(-2px);
    background: #0a5339;
    color: #ffffff;
}

.secondary-action {
    border: 1px solid #dce7dd;
    background: rgba(255,255,255,0.65);
    color: #315541;
}

.secondary-action:hover {
    background: #ffffff;
    color: #0f6848;
}

.trust-line {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 8px;
    margin-top: 25px;
    color: #829087;
    font-size: 10px;
    font-weight: 600;
}

.trust-check {
    display: grid;
    width: 17px;
    height: 17px;
    place-items: center;
    border-radius: 50%;
    background: #e0f0e4;
    color: #0f6848;
    font-size: 11px;
}

.trust-separator {
    color: #c2a15c;
}

.hero-art {
    position: relative;
    display: grid;
    min-height: 340px;
    place-items: center;
    isolation: isolate;
}

.orbit {
    position: absolute;
    width: min(78%, 360px);
    aspect-ratio: 1;
    border: 1px solid rgba(32, 112, 75, 0.12);
    border-radius: 50%;
}

.orbit-one {
    transform: scale(1.16);
}

.orbit-two {
    transform: scale(0.83);
    border-style: dashed;
}

.sun {
    position: absolute;
    top: 12%;
    right: 17%;
    width: 66px;
    height: 66px;
    border-radius: 50%;
    background: #e9c879;
    box-shadow: 0 0 0 12px rgba(233, 200, 121, 0.13);
}

.growth-card {
    position: relative;
    z-index: 2;
    width: min(76%, 300px);
    padding: 27px;
    border: 1px solid rgba(255,255,255,0.8);
    border-radius: 20px;
    background: rgba(255,255,255,0.91);
    box-shadow: 0 24px 60px rgba(35, 82, 54, 0.14);
    transform: rotate(-4deg);
}

.growth-icon {
    display: grid;
    width: 38px;
    height: 38px;
    place-items: center;
    border-radius: 12px;
    background: #e5f3e8;
    color: #0f6848;
    font-size: 22px;
}

.growth-label {
    display: block;
    margin-top: 20px;
    color: #829087;
    font-size: 10px;
    font-weight: 700;
    letter-spacing: 0.08em;
    text-transform: uppercase;
}

.growth-card strong {
    display: block;
    margin-top: 7px;
    color: #1b4934;
    font-family: Georgia, serif;
    font-size: 27px;
    font-weight: 500;
    line-height: 1.15;
}

.growth-bars {
    display: flex;
    height: 48px;
    align-items: flex-end;
    gap: 7px;
    margin-top: 18px;
}

.growth-bars i {
    display: block;
    flex: 1;
    border-radius: 5px 5px 2px 2px;
    background: #cfe5d2;
}

.growth-bars i:nth-child(1) { height: 30%; }
.growth-bars i:nth-child(2) { height: 46%; }
.growth-bars i:nth-child(3) { height: 39%; }
.growth-bars i:nth-child(4) { height: 62%; }
.growth-bars i:nth-child(5) { height: 75%; }
.growth-bars i:nth-child(6) { height: 100%; background: #178153; }

.community-badge {
    position: absolute;
    right: 1%;
    bottom: 9%;
    z-index: 3;
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 12px 16px;
    border: 1px solid #e8eee6;
    border-radius: 13px;
    background: #ffffff;
    box-shadow: 0 12px 28px rgba(35, 82, 54, 0.10);
}

.badge-icon {
    color: #c69b43;
    font-size: 24px;
}

.community-badge strong,
.community-badge small {
    display: block;
}

.community-badge strong {
    color: #294a38;
    font-size: 11px;
}

.community-badge small {
    margin-top: 3px;
    color: #849087;
    font-size: 9px;
}

.leaf {
    position: absolute;
    z-index: 1;
    width: 37px;
    height: 68px;
    border-radius: 100% 0 100% 0;
    background: #b9d6b9;
    opacity: 0.7;
}

.leaf-one {
    bottom: 13%;
    left: 7%;
    transform: rotate(-34deg);
}

.leaf-two {
    top: 14%;
    left: 13%;
    width: 24px;
    height: 46px;
    transform: rotate(35deg);
}

.intro {
    margin: 70px 0 26px;
    text-align: center;
}

.intro .section-kicker {
    justify-content: center;
    margin-bottom: 10px;
}

.intro h2,
.closing-banner h2 {
    margin: 0;
    color: #1b4531;
    font-family: Georgia, "Times New Roman", serif;
    font-size: clamp(27px, 3vw, 38px);
    font-weight: 500;
    letter-spacing: -0.025em;
}

.section-description {
    margin: 12px 0 0;
    color: #78877d;
    font-size: 13px;
}

.feature-grid {
    display: grid;
    grid-template-columns: repeat(4, 1fr);
    gap: 15px;
}

.feature-card {
    position: relative;
    min-height: 190px;
    padding: 24px 21px;
    border: 1px solid #e7ede7;
    border-radius: 16px;
    background: #ffffff;
    transition: transform 160ms ease, box-shadow 160ms ease;
}

.feature-card:hover {
    transform: translateY(-3px);
    box-shadow: 0 14px 30px rgba(28, 67, 44, 0.07);
}

.feature-number {
    position: absolute;
    top: 22px;
    right: 20px;
    color: #bdc9be;
    font-family: Georgia, serif;
    font-size: 12px;
}

.feature-icon {
    display: grid;
    width: 39px;
    height: 39px;
    place-items: center;
    border-radius: 12px;
    background: #edf5ed;
    color: #176b49;
    font-size: 21px;
}

.feature-card h3 {
    margin: 17px 0 7px;
    color: #274b37;
    font-family: Georgia, serif;
    font-size: 17px;
    font-weight: 600;
}

.feature-card p {
    margin: 0;
    color: #7b8980;
    font-size: 11px;
    line-height: 1.7;
}

.closing-banner {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 24px;
    margin-top: 54px;
    padding: 28px 34px;
    border-radius: 17px;
    background: #e9f2e8;
}

.closing-banner .section-kicker {
    margin-bottom: 8px;
    font-size: 9px;
}

.closing-banner h2 {
    font-size: 25px;
}

.closing-banner a {
    display: inline-flex;
    flex: 0 0 auto;
    align-items: center;
    gap: 18px;
    color: #0f6848;
    font-size: 12px;
    font-weight: 800;
    text-decoration: none;
}

@media (max-width: 900px) {
    .hero {
        grid-template-columns: 1fr;
    }

    .hero-art {
        min-height: 290px;
    }

    .feature-grid {
        grid-template-columns: repeat(2, 1fr);
    }
}

@media (max-width: 560px) {
    .hero {
        gap: 15px;
        padding: 28px 21px;
        border-radius: 18px;
    }

    .hero h1 {
        font-size: 43px;
    }

    .hero-art {
        min-height: 255px;
    }

    .growth-card {
        width: 70%;
        padding: 20px;
    }

    .community-badge {
        right: 0;
        bottom: 3%;
        padding: 9px 11px;
    }

    .feature-grid {
        grid-template-columns: 1fr;
    }

    .feature-card {
        min-height: 155px;
    }

    .closing-banner {
        align-items: flex-start;
        flex-direction: column;
        padding: 24px;
    }
}
:host { display: block; }
.authenticated-home { min-height: 50vh; padding: 1rem; }
.portal-error { background: #fff1f0; border: 1px solid #f2c7c2; border-radius: .5rem; color: #842c25; margin: 1rem auto; max-width: 900px; padding: 1rem; }

```

## `force-app/main/default/lwc/adasheHome/adasheHome.html`

```html
<template>
    <template if:true={isGuest}>
    <section class="hero">
        <div class="hero-copy">
            <p class="eyebrow"><span class="eyebrow-dot"></span> COMMUNITY SAVINGS, REIMAGINED</p>
            <h1>Small contributions.<br/><span>Stronger futures.</span></h1>
            <p class="hero-description">
                Adashe brings people together to save with purpose, stay accountable
                and build financial strength through trusted community groups.
            </p>
            <div class="hero-actions">
                <a class="primary-action" href="/SelfRegister">Get started <span aria-hidden="true">→</span></a>
                <a class="secondary-action" href="/login">Member sign in</a>
            </div>
            <div class="trust-line">
                <span class="trust-check" aria-hidden="true">✓</span>
                Invitation-led membership
                <span class="trust-separator">•</span>
                Transparent savings activity
            </div>
        </div>

        <div class="hero-art" aria-label="Adashe community savings illustration" role="img">
            <div class="orbit orbit-one"></div>
            <div class="orbit orbit-two"></div>
            <div class="sun"></div>
            <div class="growth-card">
                <div class="growth-icon">↗</div>
                <span class="growth-label">Growing together</span>
                <strong>One goal.<br/>Shared progress.</strong>
                <div class="growth-bars"><i></i><i></i><i></i><i></i><i></i><i></i></div>
            </div>
            <div class="community-badge">
                <span class="badge-icon">✳</span>
                <span><strong>Built on trust</strong><small>Powered by community</small></span>
            </div>
            <div class="leaf leaf-one"></div>
            <div class="leaf leaf-two"></div>
        </div>
    </section>

    <section class="intro">
        <p class="section-kicker">HOW ADASHE WORKS</p>
        <h2>A clearer way to save, together.</h2>
        <p class="section-description">The tools your savings community needs, brought into one secure place.</p>
    </section>

    <section class="feature-grid" aria-label="Adashe features">
        <article class="feature-card">
            <span class="feature-number">01</span>
            <div class="feature-icon">◎</div>
            <h3>Save as a group</h3>
            <p>Stay connected to your savings groups, membership and active cycles.</p>
        </article>
        <article class="feature-card">
            <span class="feature-number">02</span>
            <div class="feature-icon">↗</div>
            <h3>Track contributions</h3>
            <p>See contribution schedules, payment activity and outstanding amounts.</p>
        </article>
        <article class="feature-card">
            <span class="feature-number">03</span>
            <div class="feature-icon">◈</div>
            <h3>Follow your wallet</h3>
            <p>Review your simulated wallet balance and a clear ledger of activity.</p>
        </article>
        <article class="feature-card">
            <span class="feature-number">04</span>
            <div class="feature-icon">✳</div>
            <h3>Understand your turn</h3>
            <p>Follow rotation schedules and see upcoming payout information.</p>
        </article>
    </section>

    <section class="closing-banner">
        <div>
            <p class="section-kicker">YOUR COMMUNITY. YOUR GOALS.</p>
            <h2>Make progress a shared habit.</h2>
        </div>
        <a href="/login">Access your Adashe portal <span aria-hidden="true">→</span></a>
    </section>
    </template>

    <template if:false={isGuest}>
        <main class="authenticated-home">
            <template if:true={loading}>
                <lightning-spinner alternative-text="Loading your Adashe portal" size="medium"></lightning-spinner>
            </template>
            <template if:true={error}><div class="portal-error" role="alert">{error}</div></template>
            <template if:true={chairmanAvailable}><c-admin-portal-dashboard></c-admin-portal-dashboard></template>
            <template if:true={memberAvailable}><c-member-portal-dashboard></c-member-portal-dashboard></template>
        </main>
    </template>
</template>

```

## `force-app/main/default/lwc/adasheHome/adasheHome.js`

```javascript
import { LightningElement } from 'lwc';
import isGuest from '@salesforce/user/isGuest';
import getMemberDashboard from '@salesforce/apex/PortalDashboardController.getMemberDashboard';
import getChairmanOverview from '@salesforce/apex/PortalDashboardController.getChairmanOverview';

export default class AdasheHome extends LightningElement {
    isGuest = isGuest;
    loading = !isGuest;
    memberAvailable = false;
    chairmanAvailable = false;
    error;

    connectedCallback() {
        if (this.isGuest) return;
        Promise.allSettled([getMemberDashboard(), getChairmanOverview()])
            .then(([memberResult, chairmanResult]) => {
                if (memberResult.status === 'fulfilled') this.memberAvailable = true;
                if (chairmanResult.status === 'fulfilled') {
                    const overview = chairmanResult.value;
                    this.chairmanAvailable = Boolean(overview.isPlatformAdmin || overview.groupCount > 0);
                }
                if (!this.memberAvailable && !this.chairmanAvailable) {
                    this.error = 'Your portal access is not linked to an Adashe member or administered group. Contact Adashe staff.';
                }
            })
            .finally(() => { this.loading = false; });
    }
}

```

## `force-app/main/default/lwc/adminPortalDashboard/adminPortalDashboard.css`

```css
:host {
    display: block;
    color: #18364b;
    font-family: "Salesforce Sans", Arial, sans-serif;
}

.dashboard-shell { max-width: 1440px; margin: 0 auto; padding: 1.5rem; }
.page-heading, .section-heading, .group-card-top { display: flex; align-items: flex-start; justify-content: space-between; gap: 1rem; }
.page-heading { margin-bottom: 1.5rem; }
.page-heading h1 { margin: 0.2rem 0; color: #12364a; font-size: clamp(1.7rem, 3vw, 2.5rem); font-weight: 700; }
.heading-copy { margin: 0.35rem 0 0; color: #5c7182; }
.eyebrow, .section-kicker { color: #10816c; font-size: .72rem; font-weight: 700; letter-spacing: .1em; margin: 0; text-transform: uppercase; }
.scope-label { color: #607686; font-size: .78rem; text-align: right; }
.kpi-grid { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: .85rem; margin-bottom: 1rem; }
.kpi-card, .panel, .group-card { background: #fff; border: 1px solid #dfe8e7; border-radius: .8rem; box-shadow: 0 5px 18px rgb(21 54 70 / 5%); }
.kpi-card { min-height: 100px; padding: 1rem; }
.kpi-label { color: #587080; display: block; font-size: .77rem; margin-bottom: .55rem; }
.kpi-card strong { color: #15394b; display: block; font-size: clamp(1.2rem, 2vw, 1.65rem); overflow-wrap: anywhere; }
.kpi-card small { color: #687f8a; display: block; font-size: .72rem; margin-top: .35rem; }
.kpi-card_accent { border-top: 3px solid #16866f; }
.kpi-card_warning { border-top: 3px solid #d18a24; }
.panel { margin: 1rem 0; padding: clamp(1rem, 2.4vw, 1.5rem); }
.section-heading { align-items: center; margin-bottom: 1rem; }
.section-heading h2 { color: #193d4f; font-size: 1.25rem; margin: .2rem 0 0; }
.chart { align-items: flex-end; border-bottom: 1px solid #d9e4e2; display: grid; gap: .5rem; grid-template-columns: repeat(12, minmax(34px, 1fr)); min-height: 220px; overflow-x: auto; padding: 1rem 0 0; }
.chart-column { align-items: center; display: flex; flex-direction: column; gap: .45rem; min-width: 34px; }
.chart-value { color: #506b79; font-size: .63rem; max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.chart-track { align-items: flex-end; background: #edf4f2; border-radius: .35rem .35rem 0 0; display: flex; height: 135px; justify-content: center; overflow: hidden; width: min(100%, 42px); }
.chart-bar { background: linear-gradient(180deg, #27a88d, #11745f); border-radius: .3rem .3rem 0 0; min-height: 0; width: 100%; }
.chart-label { color: #526c79; font-size: .67rem; text-align: center; }
.group-grid { display: grid; gap: 1rem; grid-template-columns: repeat(2, minmax(0, 1fr)); }
.group-card { padding: 1.1rem; }
.group-type { color: #13806a; font-size: .7rem; font-weight: 700; margin: 0 0 .3rem; text-transform: uppercase; }
.group-card h3 { color: #18394b; font-size: 1.1rem; margin: 0; }
.status-pill { background: #e5f4ed; border-radius: 999px; color: #216a50; display: inline-block; font-size: .72rem; padding: .27rem .65rem; white-space: nowrap; }
.group-terms, .group-stats, .group-financials { display: grid; gap: .55rem; grid-template-columns: repeat(3, minmax(0, 1fr)); margin: 1rem 0; }
.group-terms span, .group-financials span { color: #304f60; display: flex; flex-direction: column; font-size: .8rem; gap: .25rem; overflow-wrap: anywhere; }
.group-terms b, .group-financials small { color: #718590; font-size: .69rem; font-weight: 500; }
.group-stats { border-bottom: 1px solid #e7eeed; border-top: 1px solid #e7eeed; padding: .75rem 0; }
.group-stats span { color: #5c7180; font-size: .75rem; }
.group-stats b { color: #214559; }
.group-financials strong { color: #214559; font-size: .86rem; }
.group-card lightning-button { margin-top: .25rem; }
.empty-state { background: #f4f8f7; border-radius: .65rem; color: #516b79; padding: 1.4rem; text-align: center; }
.empty-state p { margin: .2rem 0 .4rem; }
.empty-state small { color: #6d828d; }
.empty-icon { color: #15826c; font-size: 1.4rem; }
.notice { border-radius: .6rem; margin: 1rem 0; padding: .85rem 1rem; }
.notice_error { background: #fff1f0; border: 1px solid #f2c7c2; color: #842c25; }
.tab-bar { border-bottom: 1px solid #d8e4e2; display: flex; gap: .35rem; margin-bottom: 1rem; overflow-x: auto; }
.section-tab { background: transparent; border: 0; border-bottom: 3px solid transparent; color: #526c79; cursor: pointer; flex: 0 0 auto; font: inherit; font-size: .86rem; padding: .75rem .85rem; }
.section-tab:hover, .section-tab:focus-visible { background: #f0f7f5; color: #145e52; outline: 2px solid #16866f; outline-offset: -2px; }
.section-tab_active { border-bottom-color: #16866f; color: #145e52; font-weight: 700; }
.back-link { background: none; border: 0; color: #147765; cursor: pointer; font: inherit; margin: 0 0 .8rem; padding: 0; }
.table-wrap { border: 1px solid #dfe8e7; border-radius: .55rem; overflow-x: auto; }
.data-table { border-collapse: collapse; min-width: 680px; width: 100%; }
.data-table th, .data-table td { border-bottom: 1px solid #e7eeed; padding: .72rem .8rem; text-align: left; }
.data-table th { background: #f1f6f5; color: #355365; font-size: .76rem; position: sticky; top: 0; }
.data-table td { color: #294a5b; font-size: .82rem; }
.pager { align-items: center; display: flex; gap: .75rem; justify-content: flex-end; margin-top: 1rem; }
.pager span { color: #607783; font-size: .78rem; }
.filter-row { align-items: center; display: flex; gap: .75rem; justify-content: flex-end; margin: 0 0 .8rem; }
.filter-row lightning-combobox { max-width: 230px; width: 100%; }
.financial-grid { display: grid; gap: .85rem; grid-template-columns: repeat(3, minmax(0, 1fr)); }
.financial-card { background: #f4f8f7; border-radius: .55rem; padding: .9rem; }
.financial-card span { color: #5d7480; display: block; font-size: .75rem; margin-bottom: .35rem; }
.financial-card strong { color: #1a4557; font-size: 1.1rem; }
.status-filter { max-width: 230px; width: 100%; }

@media (max-width: 900px) {
    .kpi-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
    .group-grid { grid-template-columns: 1fr; }
}
@media (max-width: 560px) {
    .dashboard-shell { padding: .75rem; }
    .page-heading { align-items: flex-start; }
    .kpi-card { min-height: 90px; padding: .75rem; }
    .kpi-card strong { font-size: 1.15rem; }
    .group-terms, .group-stats, .group-financials, .financial-grid { grid-template-columns: 1fr 1fr; }
    .section-heading { align-items: flex-start; flex-direction: column; }
    .scope-label { text-align: left; }
    .chart { min-height: 190px; }
    .chart-track { height: 110px; }
}

```

## `force-app/main/default/lwc/adminPortalDashboard/adminPortalDashboard.html`

```html
<template>
    <main class="dashboard-shell">
        <template if:true={loading}>
            <lightning-spinner alternative-text="Loading Adashe dashboard" size="medium"></lightning-spinner>
        </template>

        <template if:true={error}>
            <div class="notice notice_error" role="alert">{error}</div>
        </template>

        <template if:true={overview}>
            <template if:true={isOverview}>
                <header class="page-heading">
                    <div>
                        <p class="eyebrow">{accessLabel}</p>
                        <h1>Your group portfolio</h1>
                        <p class="heading-copy">A clear view of group activity, collections and outstanding obligations.</p>
                    </div>
                    <lightning-button-icon icon-name="utility:refresh" alternative-text="Refresh dashboard"
                        title="Refresh dashboard" onclick={handleRefresh} variant="border-filled"></lightning-button-icon>
                </header>

                <section class="kpi-grid" aria-label="Portfolio summary">
                    <article class="kpi-card"><span class="kpi-label">Groups administered</span><strong>{overview.groupCount}</strong></article>
                    <article class="kpi-card"><span class="kpi-label">Active groups</span><strong>{overview.activeGroupCount}</strong></article>
                    <article class="kpi-card"><span class="kpi-label">Active members</span><strong>{overview.memberCount}</strong><small>Unique people across your groups</small></article>
                    <article class="kpi-card"><span class="kpi-label">Active cycles</span><strong>{overview.activeCycleCount}</strong></article>
                    <article class="kpi-card"><span class="kpi-label">Pending or late</span><strong>{overview.pendingContributionCount}</strong><small>Outstanding contribution obligations</small></article>
                    <article class="kpi-card kpi-card_accent"><span class="kpi-label">Collected · all cycles</span><strong>{formattedCollected}</strong></article>
                    <article class="kpi-card kpi-card_warning"><span class="kpi-label">Outstanding · all cycles</span><strong>{formattedOutstanding}</strong></article>
                    <article class="kpi-card"><span class="kpi-label">Collection performance</span><strong>{collectionRate}</strong><small>Collected divided by non-waived contributions due</small></article>
                </section>

                <section class="panel trend-panel">
                    <div class="section-heading">
                        <div><p class="eyebrow">Actual receipts</p><h2>Contribution collections</h2></div>
                        <span class="scope-label">Last 12 months · payment date</span>
                    </div>
                    <template if:true={hasTrendData}>
                        <div class="chart" role="img" aria-label="Monthly contribution collections, based on recorded contribution payments">
                            <template for:each={overviewTrend} for:item="point">
                                <div class="chart-column" key={point.label}>
                                    <span class="chart-value" title={point.accessibleLabel}>{point.formattedCollected}</span>
                                    <div class="chart-track"><div class="chart-bar" style={point.style} title={point.accessibleLabel}></div></div>
                                    <span class="chart-label">{point.label}</span>
                                </div>
                            </template>
                        </div>
                    </template>
                    <template if:false={hasTrendData}>
                        <div class="empty-state"><span class="empty-icon">↗</span><p>No recorded collections in the last 12 months.</p><small>Once contributions are recorded as paid, monthly totals will appear here.</small></div>
                    </template>
                </section>

                <section class="panel">
                    <div class="section-heading">
                        <div><p class="eyebrow">Your portfolio</p><h2>Groups under your administration</h2></div>
                        <span class="scope-label">All figures include recorded cycles</span>
                    </div>
                    <template if:true={hasGroups}>
                        <div class="group-grid">
                            <template for:each={groupCards} for:item="group">
                                <article class="group-card" key={group.groupId}>
                                    <div class="group-card-top">
                                        <div><p class="group-type">{group.groupType}</p><h3>{group.groupName}</h3></div>
                                        <span class="status-pill">{group.status}</span>
                                    </div>
                                    <div class="group-terms">
                                        <span><b>Contribution</b><lightning-formatted-number value={group.contributionAmount} format-style="currency" currency-code="NGN"></lightning-formatted-number></span>
                                        <span><b>Frequency</b>{group.frequency}</span>
                                    </div>
                                    <div class="group-stats">
                                        <span><b>{group.memberCount}</b> active members</span>
                                        <span><b>{group.activeCycleCount}</b> active cycles</span>
                                        <span><b>{group.pendingContributionCount}</b> pending or late</span>
                                    </div>
                                    <div class="group-financials">
                                        <span><small>Collected</small><strong>{group.formattedCollected}</strong></span>
                                        <span><small>Outstanding</small><strong>{group.formattedOutstanding}</strong></span>
                                        <span><small>Collection</small><strong>{group.collectionRate}</strong></span>
                                    </div>
                                    <lightning-button label="Open group dashboard" variant="brand-outline"
                                        data-group-id={group.groupId} onclick={handleOpenGroup}></lightning-button>
                                </article>
                            </template>
                        </div>
                    </template>
                    <template if:false={hasGroups}>
                        <div class="empty-state"><span class="empty-icon">◎</span><p>No groups are assigned to your administration yet.</p><small>Contact Adashe staff if you believe a group is missing.</small></div>
                    </template>
                </section>
            </template>

            <template if:false={isOverview}>
                <template if:true={sectionLoading}>
                    <lightning-spinner alternative-text="Loading group dashboard" size="medium"></lightning-spinner>
                </template>
                <template if:true={groupDashboard}>
                <header class="page-heading group-heading">
                    <div>
                        <button class="back-link" type="button" onclick={handleBackToOverview}>← Back to portfolio</button>
                        <p class="eyebrow">Group operations</p>
                        <h1>{groupDashboard.group.groupName}</h1>
                        <p class="heading-copy">{groupDashboard.group.groupType} · {groupDashboard.group.status}</p>
                    </div>
                    <lightning-button-icon icon-name="utility:refresh" alternative-text="Refresh group dashboard"
                        title="Refresh group dashboard" onclick={handleRefresh} variant="border-filled"></lightning-button-icon>
                </header>
                </template>

                <template if:true={sectionError}><div class="notice notice_error" role="alert"><p>{sectionError}</p><template if:false={groupDashboard}><lightning-button label="Back to portfolio" onclick={handleBackToOverview}></lightning-button></template></div></template>
                <template if:true={groupDashboard}>
                    <nav class="tab-bar" aria-label="Group dashboard sections">
                        <button class={overviewTabClass} data-tab="overview" aria-pressed={showOverview} onclick={handleTab}>Overview</button>
                        <button class={membersTabClass} data-tab="members" aria-pressed={showMembers} onclick={handleTab}>Members</button>
                        <button class={contributionsTabClass} data-tab="contributions" aria-pressed={showContributions} onclick={handleTab}>Contributions</button>
                        <button class={paymentsTabClass} data-tab="payments" aria-pressed={showPayments} onclick={handleTab}>Payment activity</button>
                        <button class={financialsTabClass} data-tab="financials" aria-pressed={showFinancials} onclick={handleTab}>Financial summary</button>
                        <button class={cyclesTabClass} data-tab="cycles" aria-pressed={showCycles} onclick={handleTab}>Cycles</button>
                    </nav>

                    <template if:true={showOverview}>
                        <section class="kpi-grid group-kpis" aria-label="Selected group summary">
                            <article class="kpi-card"><span class="kpi-label">Active members</span><strong>{groupDashboard.group.memberCount}</strong></article>
                            <article class="kpi-card"><span class="kpi-label">Active cycles</span><strong>{groupDashboard.group.activeCycleCount}</strong></article>
                            <article class="kpi-card"><span class="kpi-label">Pending or late</span><strong>{groupDashboard.group.pendingContributionCount}</strong></article>
                            <article class="kpi-card kpi-card_accent"><span class="kpi-label">Collected · all cycles</span><strong><lightning-formatted-number value={groupDashboard.financials.totalCollected} format-style="currency" currency-code="NGN"></lightning-formatted-number></strong></article>
                            <article class="kpi-card kpi-card_warning"><span class="kpi-label">Outstanding · all cycles</span><strong><lightning-formatted-number value={groupDashboard.financials.outstanding} format-style="currency" currency-code="NGN"></lightning-formatted-number></strong></article>
                            <article class="kpi-card"><span class="kpi-label">Collection performance</span><strong><lightning-formatted-number value={groupDashboard.financials.collectionRatePercent} maximum-fraction-digits="1"></lightning-formatted-number>%</strong></article>
                        </section>
                        <section class="panel trend-panel">
                            <div class="section-heading"><div><p class="eyebrow">Actual receipts</p><h2>Monthly collections</h2></div><span class="scope-label">Last 12 months · payment date</span></div>
                            <template if:true={hasGroupTrendData}>
                                <div class="chart" role="img" aria-label="Monthly contribution collections for this group">
                                    <template for:each={groupTrend} for:item="point">
                                        <div class="chart-column" key={point.label}>
                                            <span class="chart-value" title={point.accessibleLabel}>{point.formattedCollected}</span>
                                            <div class="chart-track"><div class="chart-bar" style={point.style} title={point.accessibleLabel}></div></div>
                                            <span class="chart-label">{point.label}</span>
                                        </div>
                                    </template>
                                </div>
                            </template>
                            <template if:false={hasGroupTrendData}><div class="empty-state"><p>No recorded collections in the last 12 months.</p><small>Failed and reversed wallet postings are excluded.</small></div></template>
                        </section>
                    </template>

                    <template if:true={showMembers}>
                        <section class="panel">
                            <div class="section-heading"><div><p class="eyebrow">Membership</p><h2>Group members</h2></div><span class="scope-label">{memberPageLabel}</span></div>
                            <template if:true={hasMembers}>
                                <div class="table-wrap"><table class="data-table"><thead><tr><th>Member</th><th>Status</th><th>Joined</th></tr></thead><tbody>
                                    <template for:each={memberPage.rows} for:item="row"><tr key={row.membershipId}><td>{row.memberName}</td><td><span class="status-pill">{row.status}</span></td><td><lightning-formatted-date-time value={row.joinDate} year="numeric" month="short" day="2-digit"></lightning-formatted-date-time></td></tr></template>
                                </tbody></table></div>
                            </template>
                            <template if:false={hasMembers}><div class="empty-state"><p>This group has no membership records.</p></div></template>
                            <div class="pager"><lightning-button label="Previous" data-kind="members" onclick={handlePrevious} disabled={memberPreviousDisabled}></lightning-button><span>{memberPageLabel}</span><lightning-button label="Next" data-kind="members" onclick={handleNext} disabled={memberNextDisabled}></lightning-button></div>
                        </section>
                    </template>

                    <template if:true={showContributions}>
                        <section class="panel">
                            <div class="section-heading"><div><p class="eyebrow">Obligations</p><h2>Contributions</h2></div><span class="scope-label">{contributionPageLabel}</span></div>
                            <div class="filter-row"><lightning-combobox class="status-filter" label="Filter by status" value={contributionStatus} options={contributionStatusOptions} onchange={handleContributionStatus}></lightning-combobox></div>
                            <template if:true={hasContributions}>
                                <div class="table-wrap"><table class="data-table"><thead><tr><th>Member</th><th>Cycle</th><th>Due date</th><th>Amount due</th><th>Amount received</th><th>Outstanding</th><th>Status</th></tr></thead><tbody>
                                    <template for:each={contributionPage.rows} for:item="row"><tr key={row.contributionId}><td>{row.memberName}</td><td>{row.cycleName}</td><td><lightning-formatted-date-time value={row.dueDate} year="numeric" month="short" day="2-digit"></lightning-formatted-date-time></td><td><lightning-formatted-number value={row.amountDue} format-style="currency" currency-code="NGN"></lightning-formatted-number></td><td><lightning-formatted-number value={row.amountPaid} format-style="currency" currency-code="NGN"></lightning-formatted-number></td><td><lightning-formatted-number value={row.outstanding} format-style="currency" currency-code="NGN"></lightning-formatted-number></td><td><span class="status-pill">{row.status}</span></td></tr></template>
                                </tbody></table></div>
                            </template>
                            <template if:false={hasContributions}><div class="empty-state"><p>No contributions match this filter.</p></div></template>
                            <div class="pager"><lightning-button label="Previous" data-kind="contributions" onclick={handlePrevious} disabled={contributionPreviousDisabled}></lightning-button><span>{contributionPageLabel}</span><lightning-button label="Next" data-kind="contributions" onclick={handleNext} disabled={contributionNextDisabled}></lightning-button></div>
                        </section>
                    </template>

                    <template if:true={showPayments}>
                        <section class="panel">
                            <div class="section-heading"><div><p class="eyebrow">Recorded contribution payments</p><h2>Payment activity</h2></div><span class="scope-label">{paymentPageLabel}</span></div>
                            <template if:true={hasPayments}>
                                <div class="table-wrap"><table class="data-table"><thead><tr><th>Payment date</th><th>Member</th><th>Cycle</th><th>Contribution</th><th>Amount recorded</th><th>Status</th></tr></thead><tbody>
                                    <template for:each={paymentPage.rows} for:item="row"><tr key={row.contributionId}><td><lightning-formatted-date-time value={row.paidDate} year="numeric" month="short" day="2-digit"></lightning-formatted-date-time></td><td>{row.memberName}</td><td>{row.cycleName}</td><td>{row.contributionNumber}</td><td><lightning-formatted-number value={row.amount} format-style="currency" currency-code="NGN"></lightning-formatted-number></td><td><span class="status-pill">{row.status}</span></td></tr></template>
                                </tbody></table></div>
                            </template>
                            <template if:false={hasPayments}><div class="empty-state"><p>No recorded payment activity is available for this group.</p><small>Only contributions with a recorded payment date are included. Reversed payments are identified and excluded from collection totals.</small></div></template>
                            <div class="pager"><lightning-button label="Previous" data-kind="payments" onclick={handlePrevious} disabled={paymentPreviousDisabled}></lightning-button><span>{paymentPageLabel}</span><lightning-button label="Next" data-kind="payments" onclick={handleNext} disabled={paymentNextDisabled}></lightning-button></div>
                        </section>
                    </template>

                    <template if:true={showFinancials}>
                        <section class="panel">
                            <div class="section-heading"><div><p class="eyebrow">Reconciled group figures</p><h2>Financial summary</h2></div><span class="scope-label">{groupDashboard.financials.scopeLabel}</span></div>
                            <div class="financial-grid">
                                <article class="financial-card"><span>Total contributions due</span><strong><lightning-formatted-number value={groupDashboard.financials.totalDue} format-style="currency" currency-code="NGN"></lightning-formatted-number></strong></article>
                                <article class="financial-card"><span>Total contributions received</span><strong><lightning-formatted-number value={groupDashboard.financials.totalCollected} format-style="currency" currency-code="NGN"></lightning-formatted-number></strong></article>
                                <article class="financial-card"><span>Outstanding contributions</span><strong><lightning-formatted-number value={groupDashboard.financials.outstanding} format-style="currency" currency-code="NGN"></lightning-formatted-number></strong></article>
                                <article class="financial-card"><span>Collection performance</span><strong><lightning-formatted-number value={groupDashboard.financials.collectionRatePercent} maximum-fraction-digits="1"></lightning-formatted-number>%</strong></article>
                                <article class="financial-card"><span>Payouts recorded as paid</span><strong><lightning-formatted-number value={groupDashboard.financials.payoutsPaid} format-style="currency" currency-code="NGN"></lightning-formatted-number></strong></article>
                                <article class="financial-card"><span>Pending payouts</span><strong><lightning-formatted-number value={groupDashboard.financials.payoutsPending} format-style="currency" currency-code="NGN"></lightning-formatted-number></strong></article>
                                <article class="financial-card"><span>Reversed payouts</span><strong><lightning-formatted-number value={groupDashboard.financials.payoutsReversed} format-style="currency" currency-code="NGN"></lightning-formatted-number></strong></article>
                            </div>
                            <div class="section-heading payout-heading"><div><p class="eyebrow">Group distributions</p><h2>Recent payouts</h2></div></div>
                            <template if:true={hasPayouts}><div class="table-wrap"><table class="data-table"><thead><tr><th>Recipient</th><th>Cycle</th><th>Amount</th><th>Status</th><th>Paid date</th></tr></thead><tbody>
                                <template for:each={groupDashboard.payouts} for:item="payout"><tr key={payout.payoutId}><td>{payout.memberName}</td><td>{payout.cycleName}</td><td><lightning-formatted-number value={payout.amount} format-style="currency" currency-code="NGN"></lightning-formatted-number></td><td><span class="status-pill">{payout.status}</span></td><td><template if:true={payout.paidDate}><lightning-formatted-date-time value={payout.paidDate} year="numeric" month="short" day="2-digit"></lightning-formatted-date-time></template><template if:false={payout.paidDate}>—</template></td></tr></template>
                            </tbody></table></div></template>
                            <template if:false={hasPayouts}><div class="empty-state"><p>No payouts are recorded for this group.</p></div></template>
                        </section>
                    </template>

                    <template if:true={showCycles}>
                        <section class="panel"><div class="section-heading"><div><p class="eyebrow">Cycle history</p><h2>Savings cycles</h2></div><span class="scope-label">Terms shown from locked snapshots when available</span></div>
                            <template if:true={hasCycles}><div class="table-wrap"><table class="data-table"><thead><tr><th>Cycle</th><th>Status</th><th>Start</th><th>End</th><th>Contribution</th><th>Frequency</th><th>Received</th><th>Outstanding</th></tr></thead><tbody>
                                <template for:each={groupDashboard.cycles} for:item="cycle"><tr key={cycle.cycleId}><td>{cycle.cycleName}</td><td><span class="status-pill">{cycle.status}</span></td><td><lightning-formatted-date-time value={cycle.startDate} year="numeric" month="short" day="2-digit"></lightning-formatted-date-time></td><td><lightning-formatted-date-time value={cycle.endDate} year="numeric" month="short" day="2-digit"></lightning-formatted-date-time></td><td><template if:true={cycle.contributionAmount}><lightning-formatted-number value={cycle.contributionAmount} format-style="currency" currency-code="NGN"></lightning-formatted-number></template><template if:false={cycle.contributionAmount}>—</template></td><td>{cycle.contributionFrequency}</td><td><lightning-formatted-number value={cycle.totalCollected} format-style="currency" currency-code="NGN"></lightning-formatted-number></td><td><lightning-formatted-number value={cycle.outstanding} format-style="currency" currency-code="NGN"></lightning-formatted-number></td></tr></template>
                            </tbody></table></div></template>
                            <template if:false={hasCycles}><div class="empty-state"><p>This group has no savings cycles yet.</p></div></template>
                        </section>
                    </template>
                </template>
            </template>
        </template>
    </main>
</template>

```

## `force-app/main/default/lwc/adminPortalDashboard/adminPortalDashboard.js`

```javascript
import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getChairmanOverview
    from '@salesforce/apex/PortalDashboardController.getChairmanOverview';
import getChairmanGroupDashboard
    from '@salesforce/apex/PortalDashboardController.getChairmanGroupDashboard';
import getChairmanMembers
    from '@salesforce/apex/PortalDashboardController.getChairmanMembers';
import getChairmanContributions
    from '@salesforce/apex/PortalDashboardController.getChairmanContributions';
import getChairmanPayments
    from '@salesforce/apex/PortalDashboardController.getChairmanPayments';

const PAGE_SIZE = 25;

export default class AdminPortalDashboard extends LightningElement {
    overview;
    wiredOverviewResult;
    groupDashboard;
    selectedGroupId;
    activeTab = 'overview';
    loading = true;
    sectionLoading = false;
    error;
    sectionError;
    memberPage;
    contributionPage;
    paymentPage;
    memberPageNumber = 0;
    contributionPageNumber = 0;
    paymentPageNumber = 0;
    contributionStatus = 'All';

    contributionStatusOptions = [
        { label: 'All contributions', value: 'All' },
        { label: 'Pending', value: 'Pending' },
        { label: 'Late', value: 'Late' },
        { label: 'Paid', value: 'Paid' },
        { label: 'Waived', value: 'Waived' }
    ];

    @wire(getChairmanOverview)
    wiredOverview(result) {
        this.wiredOverviewResult = result;
        this.loading = false;
        if (result.data) {
            this.overview = result.data;
            this.error = undefined;
        } else if (result.error) {
            this.overview = undefined;
            this.error = this.reduceError(result.error);
        }
    }

    get hasGroups() {
        return (this.overview?.groups?.length || 0) > 0;
    }

    get isOverview() {
        return !this.selectedGroupId;
    }

    get isChairmanMode() {
        return !this.overview?.isPlatformAdmin;
    }

    get accessLabel() {
        return this.overview?.isPlatformAdmin ? 'Platform Administrator' : 'Group Chairman';
    }

    get formattedCollected() {
        return this.currency(this.overview?.totalCollected);
    }

    get formattedOutstanding() {
        return this.currency(this.overview?.outstandingAmount);
    }

    get collectionRate() {
        return `${(this.overview?.collectionRatePercent || 0).toFixed(1)}%`;
    }

    get groupCards() {
        return (this.overview?.groups || []).map((group) => ({
            ...group,
            formattedCollected: this.currency(group.collectedAmount),
            formattedOutstanding: this.currency(group.outstandingAmount),
            collectionRate: `${(group.collectionRatePercent || 0).toFixed(1)}%`
        }));
    }

    get overviewTrend() {
        return this.toChartPoints(this.overview?.trend || []);
    }

    get groupTrend() {
        return this.toChartPoints(this.groupDashboard?.trend || []);
    }

    get hasTrendData() {
        return this.overviewTrend.some((point) => point.collected > 0);
    }

    get hasGroupTrendData() {
        return this.groupTrend.some((point) => point.collected > 0);
    }

    get showOverview() { return this.activeTab === 'overview'; }
    get showMembers() { return this.activeTab === 'members'; }
    get showContributions() { return this.activeTab === 'contributions'; }
    get showPayments() { return this.activeTab === 'payments'; }
    get showFinancials() { return this.activeTab === 'financials'; }
    get showCycles() { return this.activeTab === 'cycles'; }
    get hasMembers() { return (this.memberPage?.rows?.length || 0) > 0; }
    get hasContributions() { return (this.contributionPage?.rows?.length || 0) > 0; }
    get hasPayments() { return (this.paymentPage?.rows?.length || 0) > 0; }
    get hasCycles() { return (this.groupDashboard?.cycles?.length || 0) > 0; }
    get hasPayouts() { return (this.groupDashboard?.payouts?.length || 0) > 0; }

    get memberPageLabel() { return this.pageLabel(this.memberPage, this.memberPageNumber); }
    get contributionPageLabel() { return this.pageLabel(this.contributionPage, this.contributionPageNumber); }
    get paymentPageLabel() { return this.pageLabel(this.paymentPage, this.paymentPageNumber); }
    get memberPreviousDisabled() { return this.memberPageNumber <= 0 || this.sectionLoading; }
    get contributionPreviousDisabled() { return this.contributionPageNumber <= 0 || this.sectionLoading; }
    get paymentPreviousDisabled() { return this.paymentPageNumber <= 0 || this.sectionLoading; }
    get memberNextDisabled() { return !this.hasNext(this.memberPage, this.memberPageNumber) || this.sectionLoading; }
    get contributionNextDisabled() { return !this.hasNext(this.contributionPage, this.contributionPageNumber) || this.sectionLoading; }
    get paymentNextDisabled() { return !this.hasNext(this.paymentPage, this.paymentPageNumber) || this.sectionLoading; }

    get overviewTabClass() { return this.tabClass('overview'); }
    get membersTabClass() { return this.tabClass('members'); }
    get contributionsTabClass() { return this.tabClass('contributions'); }
    get paymentsTabClass() { return this.tabClass('payments'); }
    get financialsTabClass() { return this.tabClass('financials'); }
    get cyclesTabClass() { return this.tabClass('cycles'); }

    async handleOpenGroup(event) {
        const groupId = event.currentTarget.dataset.groupId;
        if (!groupId) return;
        this.selectedGroupId = groupId;
        this.activeTab = 'overview';
        this.groupDashboard = undefined;
        this.sectionError = undefined;
        this.sectionLoading = true;
        try {
            this.groupDashboard = await getChairmanGroupDashboard({ groupId });
        } catch (error) {
            this.groupDashboard = undefined;
            this.sectionError = this.reduceError(error);
        } finally {
            this.sectionLoading = false;
        }
    }

    handleBackToOverview() {
        this.selectedGroupId = undefined;
        this.groupDashboard = undefined;
        this.memberPage = undefined;
        this.contributionPage = undefined;
        this.paymentPage = undefined;
        this.sectionError = undefined;
        this.refreshOverview();
    }

    async handleTab(event) {
        const tab = event.currentTarget.dataset.tab;
        if (!tab || tab === this.activeTab) return;
        this.activeTab = tab;
        this.sectionError = undefined;
        if (tab === 'members' && !this.memberPage) await this.loadMembers(0);
        if (tab === 'contributions' && !this.contributionPage) await this.loadContributions(0);
        if (tab === 'payments' && !this.paymentPage) await this.loadPayments(0);
    }

    async handleContributionStatus(event) {
        this.contributionStatus = event.detail.value;
        this.contributionPageNumber = 0;
        await this.loadContributions(0);
    }

    async handlePrevious(event) {
        const kind = event.currentTarget.dataset.kind;
        const nextPage = Math.max(0, this.pageNumber(kind) - 1);
        await this.loadPage(kind, nextPage);
    }

    async handleNext(event) {
        const kind = event.currentTarget.dataset.kind;
        await this.loadPage(kind, this.pageNumber(kind) + 1);
    }

    async handleRefresh() {
        this.sectionError = undefined;
        if (this.selectedGroupId) {
            await this.handleOpenGroup({ currentTarget: { dataset: { groupId: this.selectedGroupId } } });
            if (this.activeTab === 'members') await this.loadMembers(this.memberPageNumber);
            if (this.activeTab === 'contributions') await this.loadContributions(this.contributionPageNumber);
            if (this.activeTab === 'payments') await this.loadPayments(this.paymentPageNumber);
        } else {
            await this.refreshOverview();
        }
    }

    async refreshOverview() {
        this.loading = true;
        try {
            await refreshApex(this.wiredOverviewResult);
        } catch (error) {
            this.error = this.reduceError(error);
        } finally {
            this.loading = false;
        }
    }

    async loadPage(kind, pageNumber) {
        if (kind === 'members') return this.loadMembers(pageNumber);
        if (kind === 'contributions') return this.loadContributions(pageNumber);
        if (kind === 'payments') return this.loadPayments(pageNumber);
        return undefined;
    }

    async loadMembers(pageNumber) {
        this.sectionLoading = true;
        this.sectionError = undefined;
        try {
            this.memberPage = await getChairmanMembers({
                groupId: this.selectedGroupId, pageNumber, pageSize: PAGE_SIZE
            });
            this.memberPageNumber = this.memberPage.pageNumber;
        } catch (error) {
            this.sectionError = this.reduceError(error);
        } finally { this.sectionLoading = false; }
    }

    async loadContributions(pageNumber) {
        this.sectionLoading = true;
        this.sectionError = undefined;
        try {
            this.contributionPage = await getChairmanContributions({
                groupId: this.selectedGroupId, status: this.contributionStatus,
                pageNumber, pageSize: PAGE_SIZE
            });
            this.contributionPageNumber = this.contributionPage.pageNumber;
        } catch (error) {
            this.sectionError = this.reduceError(error);
        } finally { this.sectionLoading = false; }
    }

    async loadPayments(pageNumber) {
        this.sectionLoading = true;
        this.sectionError = undefined;
        try {
            this.paymentPage = await getChairmanPayments({
                groupId: this.selectedGroupId, pageNumber, pageSize: PAGE_SIZE
            });
            this.paymentPageNumber = this.paymentPage.pageNumber;
        } catch (error) {
            this.sectionError = this.reduceError(error);
        } finally { this.sectionLoading = false; }
    }

    pageNumber(kind) {
        if (kind === 'members') return this.memberPageNumber;
        if (kind === 'contributions') return this.contributionPageNumber;
        return this.paymentPageNumber;
    }

    pageLabel(page, pageNumber) {
        if (!page?.totalRows) return 'No records';
        const first = pageNumber * page.pageSize + 1;
        const last = Math.min(first + page.pageSize - 1, page.totalRows);
        return `${first}–${last} of ${page.totalRows}`;
    }

    hasNext(page, pageNumber) {
        return Boolean(page && (pageNumber + 1) * page.pageSize < page.totalRows);
    }

    tabClass(tab) {
        return this.activeTab === tab ? 'section-tab section-tab_active' : 'section-tab';
    }

    toChartPoints(points) {
        const max = Math.max(0, ...points.map((point) => point.collected || 0));
        return points.map((point) => {
            const collected = Number(point.collected) || 0;
            const height = max > 0 ? Math.max(4, (collected / max) * 100) : 0;
            return {
                ...point,
                collected,
                formattedCollected: this.currency(collected),
                style: `height:${height}%;`,
                accessibleLabel: `${point.label}: ${this.currency(collected)} collected`
            };
        });
    }

    currency(value) {
        return new Intl.NumberFormat('en-NG', {
            style: 'currency', currency: 'NGN', maximumFractionDigits: 2
        }).format(Number(value) || 0);
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) return error.body.map((item) => item.message).join(', ');
        return error?.body?.message || error?.message || 'Unable to load this dashboard section.';
    }
}

```

## `force-app/main/default/lwc/adminPortalDashboard/adminPortalDashboard.js-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<LightningComponentBundle xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>68.0</apiVersion>
    <isExposed>true</isExposed>
    <masterLabel>Adashe Administrator Dashboard</masterLabel>
    <description>Authorized chairman and platform administrator portfolio and group operations dashboard.</description>
    <targets>
        <target>lightningCommunity__Page</target>
        <target>lightningCommunity__Default</target>
        <target>lightning__AppPage</target>
        <target>lightning__HomePage</target>
    </targets>
</LightningComponentBundle>

```

## `force-app/main/default/objects/Member__c/Member__c.object-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<CustomObject xmlns="http://soap.sforce.com/2006/04/metadata">
    <actionOverrides>
        <actionName>Accept</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Accept</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Accept</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>CancelEdit</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>CancelEdit</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>CancelEdit</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Clone</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Clone</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Clone</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Delete</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Delete</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Delete</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Edit</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Edit</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Edit</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>List</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>List</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>List</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>New</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>New</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>New</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>SaveEdit</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>SaveEdit</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>SaveEdit</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Tab</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Tab</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Tab</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>View</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>View</actionName>
        <formFactor>Large</formFactor>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>View</actionName>
        <formFactor>Small</formFactor>
        <type>Default</type>
    </actionOverrides>
    <allowInChatterGroups>false</allowInChatterGroups>
    <compactLayoutAssignment>SYSTEM</compactLayoutAssignment>
    <deploymentStatus>Deployed</deploymentStatus>
    <description>A person who saves in one or more groups.</description>
    <enableActivities>false</enableActivities>
    <enableBulkApi>true</enableBulkApi>
    <enableFeeds>false</enableFeeds>
    <enableHistory>false</enableHistory>
    <enableLicensing>false</enableLicensing>
    <enableReports>true</enableReports>
    <enableSearch>true</enableSearch>
    <enableSharing>true</enableSharing>
    <enableStreamingApi>true</enableStreamingApi>
    <externalSharingModel>Private</externalSharingModel>
    <label>Member</label>
    <nameField>
        <label>Member Name</label>
        <type>Text</type>
    </nameField>
    <pluralLabel>Members</pluralLabel>
    <searchLayouts></searchLayouts>
    <sharingModel>Private</sharingModel>
    <sharingReasons>
        <fullName>Portal_Member_Access__c</fullName>
        <label>Portal Member Access</label>
    </sharingReasons>
    <sharingReasons>
        <fullName>Group_Chairman_Access__c</fullName>
        <label>Group Chairman Access</label>
    </sharingReasons>
    <visibility>Public</visibility>
</CustomObject>

```

## `force-app/main/default/objects/Member__c/sharingReasons/Group_Chairman_Access__c.sharingReason-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<SharingReason xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>Group_Chairman_Access__c</fullName>
    <label>Group Chairman Access</label>
</SharingReason>

```

## `force-app/main/default/permissionsets/Adashe_Portal_Dashboard.permissionset-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<PermissionSet xmlns="http://soap.sforce.com/2006/04/metadata">
    <label>Adashe Portal Dashboard</label>
    <description>Read access required by the Adashe member and group administrator dashboards.</description>

    <classAccesses>
        <apexClass>PortalDashboardController</apexClass>
        <enabled>true</enabled>
    </classAccesses>
    <classAccesses>
        <apexClass>ChairmanDashboardService</apexClass>
        <enabled>true</enabled>
    </classAccesses>
    <classAccesses>
        <apexClass>MemberContributionController</apexClass>
        <enabled>true</enabled>
    </classAccesses>

    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>false</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Member__c</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>
    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>false</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Membership__c</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>
    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>false</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Savings_Group__c</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>
    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>false</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Savings_Cycle__c</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>
<objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>false</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Rotation_Slot__c</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>

    <fieldPermissions>
        <editable>false</editable>
        <field>Member__c.User__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Membership__c.Member__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Membership__c.Savings_Group__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Membership__c.Status__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Membership__c.Join_Date__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Group__c.Group_Type__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Group__c.Contribution_Amount__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Group__c.Frequency__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Group__c.Status__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Group__c.Admin__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Cycle__c.Savings_Group__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Cycle__c.Start_Date__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Cycle__c.End_Date__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Cycle__c.Status__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Cycle__c.Interest_Type__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Cycle__c.Interest_Rate__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Cycle__c.Contribution_Amount_Snapshot__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Savings_Cycle__c.Contribution_Frequency_Snapshot__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Contribution__c.Savings_Cycle__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Contribution__c.Membership__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Contribution__c.Due_Date__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Contribution__c.Paid_Date__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Contribution__c.Amount_Due__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Contribution__c.Amount_Paid__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Contribution__c.Status__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Rotation_Slot__c.Position__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Rotation_Slot__c.Payout_Date__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Payout__c.Total__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Payout__c.Status__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Payout__c.Paid_Date__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Payout__c.Savings_Cycle__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <fieldPermissions>
        <editable>false</editable>
        <field>Payout__c.Membership__c</field>
        <readable>true</readable>
    </fieldPermissions>
    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>false</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Contribution__c</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>
    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>false</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Payout__c</object>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>
</PermissionSet>

```

