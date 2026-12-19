import { LightningElement } from 'lwc';
import createGroupApex from '@salesforce/apex/StaffGroupOnboardingController.createGroup';
import previewCsv from '@salesforce/apex/StaffGroupOnboardingController.previewCsv';
import importCsv from '@salesforce/apex/StaffGroupOnboardingController.importCsv';

export default class StaffGroupOnboarding extends LightningElement {
    groupName = ''; description = ''; groupType = ''; frequency = ''; contributionAmount; chairmanId;
    groupId; csvText; previewRows = []; message = ''; errorMessage = ''; isLoading = false;
    groupTypeOptions = [
        { label: 'Fixed Savings', value: 'Fixed Savings' },
        { label: 'Savings With Interest', value: 'Savings With Interest' },
        { label: 'Rotating', value: 'Rotating' }
    ];
    frequencyOptions = [{ label: 'Weekly', value: 'Weekly' }, { label: 'Monthly', value: 'Monthly' }];
    columns = [
        { label: 'Row', fieldName: 'rowNumber', type: 'number' },
        { label: 'First name', fieldName: 'firstName' }, { label: 'Last name', fieldName: 'lastName' },
        { label: 'Email', fieldName: 'email' }, { label: 'Result', fieldName: 'outcome' },
        { label: 'Details', fieldName: 'message' }
    ];
    get hasInvalidRows() { return !this.previewRows.length || this.previewRows.some(row => !row.valid); }
    handleField(event) { this[event.target.dataset.field] = event.detail.value; }
    handleChairman(event) { this.chairmanId = event.detail.recordId; }
    async createGroup() {
        this.clearMessages();
        if (![...this.template.querySelectorAll('lightning-input, lightning-combobox, lightning-record-picker')].every(input => input.reportValidity())) return;
        this.isLoading = true;
        try {
            this.groupId = await createGroupApex({
                groupName: this.groupName, description: this.description, groupType: this.groupType,
                contributionAmount: Number(this.contributionAmount), frequency: this.frequency, chairmanId: this.chairmanId
            });
            this.message = 'Group created. Upload the member CSV. A platform admin must assign Adashe_Portal_Dashboard and Adashe_Chairman_Dashboard to the selected chairman before portal access.';
        } catch (error) { this.errorMessage = error?.body?.message || 'Group creation failed.'; }
        finally { this.isLoading = false; }
    }
    async handleFile(event) {
        this.clearMessages(); this.previewRows = [];
        const file = event.target.files?.[0]; if (!file) return;
        this.isLoading = true;
        try {
            this.csvText = await file.text();
            this.previewRows = await previewCsv({ groupId: this.groupId, csvText: this.csvText });
            this.message = `${this.previewRows.length} CSV rows reviewed. Resolve invalid rows before importing.`;
        } catch (error) { this.errorMessage = error?.body?.message || 'The CSV could not be previewed.'; }
        finally { this.isLoading = false; }
    }
    async importMembers() {
        this.clearMessages(); this.isLoading = true;
        try {
            const result = await importCsv({ groupId: this.groupId, csvText: this.csvText });
            this.message = `${result.membershipsCreated} memberships created; ${result.membersCreated} new member records; ${result.invitationsQueued} invitations queued.`;
            this.previewRows = [];
        } catch (error) { this.errorMessage = error?.body?.message || 'Member import failed.'; }
        finally { this.isLoading = false; }
    }
    clearMessages() { this.message = ''; this.errorMessage = ''; }
}
