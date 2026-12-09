import { LightningElement, api, wire, track } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import getPublishedJobs from '@salesforce/apex/TM_CareersService.getPublishedJobs';

const DEBOUNCE_MS = 200;

export default class TmRecruitmentJobBoard extends LightningElement {
    /** Object URL prefix after /s/, e.g. job-opening (public detail page). */
    @api detailBasePath = 'job-opening';
    @api pageTitle = 'Published Jobs';
    @api pageSubtitle = 'Search open roles by job title and apply.';
    @api companyName = 'Government of the Future';

    @track nameFilter = '';

    _allJobs = [];
    isLoading = true;
    hasError = false;
    _debounceTimer;
    _prefillPending = false;

    /** Supports deep links from Home: /job-board?q=<title> */
    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        const q = pageRef && pageRef.state && pageRef.state.q;
        if (q && q !== this.nameFilter) {
            this.nameFilter = q;
            this._prefillPending = true;
        }
    }

    renderedCallback() {
        if (!this._prefillPending) {
            return;
        }
        const input = this.template.querySelector('.tm-rjb__input');
        if (input) {
            input.value = this.nameFilter;
            this._prefillPending = false;
        }
    }

    @wire(getPublishedJobs, { searchKey: '', department: '', location: '' })
    wiredJobs({ error, data }) {
        this.isLoading = false;
        if (data) {
            this._allJobs = data;
            this.hasError = false;
        } else if (error) {
            // eslint-disable-next-line no-console
            console.error('tmRecruitmentJobBoard: getPublishedJobs error', error);
            this.hasError = true;
            this._allJobs = [];
        }
    }

    get jobs() {
        const key = (this.nameFilter || '').trim().toLowerCase();
        const filtered = key
            ? this._allJobs.filter((job) => {
                  const title = (job.jobTitle || job.name || '').toLowerCase();
                  const reqNum = (job.requisitionNumber || '').toLowerCase();
                  return title.includes(key) || reqNum.includes(key);
              })
            : this._allJobs;

        const base = this._communityBase();
        const detailPath = (this.detailBasePath || 'job-opening').replace(/^\/+/, '');

        return filtered.map((job) => {
            const title = job.jobTitle || job.name;
            return {
                ...job,
                displayTitle: title,
                detailHref: `${base}/${detailPath}?recordId=${encodeURIComponent(job.id)}`,
                viewLabel: `View details for ${title}`,
                metaParts: [job.department, job.location, job.employmentType]
                    .filter(Boolean)
                    .join(' · '),
                closeLabel: job.closeDate ? `Closes ${job.closeDate}` : ''
            };
        });
    }

    get hasTotal() {
        return !this.isLoading && !this.hasError && this._allJobs.length > 0;
    }

    get totalLabel() {
        const n = this._allJobs.length;
        return n === 1 ? '1 position' : `${n} positions`;
    }

    get resultCountLabel() {
        const n = this.jobs.length;
        const noun = n === 1 ? 'job' : 'jobs';
        if (this.hasActiveFilter) {
            return `Showing ${n} of ${this._allJobs.length} jobs`;
        }
        return `${n} ${noun}`;
    }

    get hasActiveFilter() {
        return (this.nameFilter || '').trim().length > 0;
    }

    get hasResults() {
        return !this.isLoading && !this.hasError && this.jobs.length > 0;
    }

    get showEmpty() {
        return !this.isLoading && !this.hasError && this.jobs.length === 0;
    }

    get emptyTitle() {
        return this.hasActiveFilter
            ? 'No jobs match that title'
            : 'No published jobs right now';
    }

    get emptyMessage() {
        return this.hasActiveFilter
            ? 'Try a different title, or clear the filter to see all openings.'
            : 'Check back soon — new roles are posted regularly.';
    }

    handleNameInput(event) {
        const value = event.target.value;
        window.clearTimeout(this._debounceTimer);
        this._debounceTimer = window.setTimeout(() => {
            this.nameFilter = value;
        }, DEBOUNCE_MS);
    }

    handleSearchSubmit(event) {
        event.preventDefault();
        window.clearTimeout(this._debounceTimer);
        const input = this.template.querySelector('.tm-rjb__input');
        this.nameFilter = input ? input.value : this.nameFilter;
    }

    handleClear() {
        this.nameFilter = '';
        const input = this.template.querySelector('.tm-rjb__input');
        if (input) {
            input.value = '';
            input.focus();
        }
    }

    disconnectedCallback() {
        window.clearTimeout(this._debounceTimer);
    }

    /**
     * Experience links that start with "/" resolve to the site root host
     * (missing /recruitmentapplicant/s) and hit Service Not Available.
     * Build from the current community /s/ base instead.
     */
    _communityBase() {
        try {
            const path = window.location.pathname || '';
            const idx = path.indexOf('/s/');
            if (idx >= 0) {
                return path.substring(0, idx + 2);
            }
        } catch (e) {
            // ignore
        }
        return '/recruitmentapplicant/s';
    }
}
