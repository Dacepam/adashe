import { LightningElement, wire } from 'lwc';
import getMyContributions
    from '@salesforce/apex/MemberContributionController.getMyContributions';

const COLUMNS = [
    { label: 'Contribution', fieldName: 'contributionNumber' },
    { label: 'Group', fieldName: 'groupName' },
    { label: 'Due Date', fieldName: 'dueDate', type: 'date' },
    { label: 'Paid Date', fieldName: 'paidDate', type: 'date' },
    { label: 'Amount Due', fieldName: 'amountDue', type: 'currency' },
    { label: 'Amount Paid', fieldName: 'amountPaid', type: 'currency' },
    { label: 'Status', fieldName: 'status' },
    {
        label: 'Interest Eligible',
        fieldName: 'interestEligible',
        type: 'boolean'
    }
];

export default class MemberContributionView extends LightningElement {
    columns = COLUMNS;
    rows;
    error;

    @wire(getMyContributions)
    wiredContributions({ data, error }) {
        if (data) {
            this.rows = data;
            this.error = undefined;
        } else if (error) {
            this.rows = undefined;
            this.error = error.body?.message || 'Unable to load contributions.';
        }
    }

    get hasRows() { return this.rows.length > 0; }
    get isEmpty() {
        return this.rows && this.rows.length === 0;
    }
}
