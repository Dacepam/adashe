import { LightningElement } from 'lwc';

export default class AdasheEnquiryForm extends LightningElement {
    submitted = false;
    applicantType = '';
    returnUrl = '';
    companyValue = 'Adashe Enquiry';

    connectedCallback() {
        const currentUrl = new URL(window.location.href);
        this.returnUrl = `${currentUrl.origin}${currentUrl.pathname}?enquiry=received#enquiry`;
        this.submitted = currentUrl.searchParams.get('enquiry') === 'received';
    }

    handleApplicantTypeChange(event) {
        this.applicantType = event.target.value;
    }

    handleSubmit(event) {
        const groupName = this.template.querySelector('#groupName')?.value?.trim();
        this.companyValue = groupName || 'Individual applicant';

        // Web-to-Lead requires the standard Company field.
        const companyInput = this.template.querySelector('input[name="company"]');
        if (companyInput) {
            companyInput.value = this.companyValue;
        }
    }
}
