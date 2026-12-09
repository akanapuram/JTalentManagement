import { LightningElement, api, track, wire } from 'lwc';
import getPublishedJobs from '@salesforce/apex/TM_CareersService.getPublishedJobs';
import isGuest from '@salesforce/user/isGuest';

const LEADERS = [
    {
        id: 'ceo',
        role: 'Chief Executive Officer',
        shortRole: 'CEO',
        name: 'Elena Vargas',
        initials: 'EV',
        accent: 'ceo',
        summary: 'Leads Government of the Future’s federal mission and operating agenda.',
        background:
            'Elena has served as CEO of Government of the Future for six years, after senior roles at OMB and a Cabinet-level digital services office. ' +
            'She sets agency strategy across shared services, workforce modernization, and cross-department delivery partnerships. ' +
            'She holds an MPA from Georgetown and chairs an interagency council on the future of federal work.'
    },
    {
        id: 'cfo',
        role: 'Chief Financial Officer',
        shortRole: 'CFO',
        name: 'Marcus Chen',
        initials: 'MC',
        accent: 'cfo',
        summary: 'Oversees federal appropriations, working capital funds, and fiscal controls.',
        background:
            'Marcus manages budgeting, acquisition finance, and performance reporting for Government of the Future’s federal services portfolio. ' +
            'He previously led financial management for a large shared-services bureau and helped stand up multi-year IT working capital models. ' +
            'He is a CPA and regularly briefs Appropriation and oversight staff on stewardship of taxpayer resources.'
    },
    {
        id: 'cto',
        role: 'Chief Technology Officer',
        shortRole: 'CTO',
        name: 'Priya Nair',
        initials: 'PN',
        accent: 'cto',
        summary: 'Delivers secure, accessible platforms for federal agencies and the public.',
        background:
            'Priya leads engineering, cybersecurity, and platform reliability for Government of the Future’s federal technology services. ' +
            'She previously built citizen-facing and internal systems for large federal programs and champions Zero Trust, FedRAMP-ready delivery, and Section 508 accessibility. ' +
            'She holds an M.S. in Computer Science and mentors technologists entering federal service.'
    }
];


const FEATURED_COUNT = 3;

const STEPS = [
    { n: 1, title: 'Apply', body: 'Upload your resume, add a cover letter, and submit in a few minutes.' },
    { n: 2, title: 'Interview', body: 'A recruiter reviews your application and schedules interviews with the team.' },
    { n: 3, title: 'Offer', body: 'Selected candidates receive an offer to review and accept online.' },
    { n: 4, title: 'Onboard', body: 'We welcome you aboard with benefits enrollment and a clear first-week plan.' }
];

export default class TmRecruitmentHome extends LightningElement {
    @api jobsPath = 'job-board';
    @api detailPath = 'job-opening';
    @api applicationsPath = 'tm-applications';
    @api companyName = 'Government of the Future';

    @track openIds = [];

    steps = STEPS;
    jobs = [];
    jobsLoading = true;
    jobsError = false;
    _query = '';

    @wire(getPublishedJobs, { searchKey: '', department: '', location: '' })
    wiredJobs({ data, error }) {
        if (data) {
            this.jobs = data;
            this.jobsError = false;
            this.jobsLoading = false;
        } else if (error) {
            this.jobs = [];
            this.jobsError = true;
            this.jobsLoading = false;
        }
    }

    get isGuestUser() {
        return isGuest;
    }

    get hasJobCount() {
        return !this.jobsLoading && !this.jobsError && this.jobs.length > 0;
    }

    get jobCountLabel() {
        const n = this.jobs.length;
        return n === 1 ? '1 position' : `${n} positions`;
    }

    get featuredJobs() {
        const base = this._communityBase();
        const detail = (this.detailPath || 'job-opening').replace(/^\//, '');
        return this.jobs.slice(0, FEATURED_COUNT).map((job) => ({
            id: job.id,
            title: job.jobTitle || job.name,
            meta: [job.department, job.location, job.employmentType].filter(Boolean).join(' · ') || job.requisitionNumber,
            salaryRange: job.salaryRange,
            closeLabel: job.closeDate ? `Closes ${job.closeDate}` : '',
            href: `${base}/${detail}?recordId=${encodeURIComponent(job.id)}`
        }));
    }

    get hasFeaturedJobs() {
        return !this.jobsLoading && this.jobs.length > 0;
    }

    get showJobsEmpty() {
        return !this.jobsLoading && this.jobs.length === 0;
    }

    get jobsHref() {
        return `${this._communityBase()}/${(this.jobsPath || 'job-board').replace(/^\//, '')}`;
    }

    get applicationsHref() {
        return `${this._communityBase()}/${(this.applicationsPath || 'tm-applications').replace(/^\//, '')}`;
    }

    get leaders() {
        const open = new Set(this.openIds);
        return LEADERS.map((leader) => {
            const isOpen = open.has(leader.id);
            return {
                ...leader,
                isOpen,
                bioId: `tm-rh-bio-${leader.id}`,
                cardClass: `tm-rh__leader${isOpen ? ' tm-rh__leader--open' : ''}`,
                avatarClass: `tm-rh__avatar tm-rh__avatar--${leader.accent}`,
                ariaExpanded: isOpen ? 'true' : 'false',
                toggleLabel: isOpen ? 'Hide background' : 'Read background'
            };
        });
    }

    handleQueryInput(event) {
        this._query = event.target.value || '';
    }

    handleSearch(event) {
        event.preventDefault();
        const q = this._query.trim();
        const url = q ? `${this.jobsHref}?q=${encodeURIComponent(q)}` : this.jobsHref;
        window.location.assign(url);
    }

    handleToggle(event) {
        const id = event.currentTarget.dataset.id;
        if (!id) {
            return;
        }
        this.openIds = this.openIds.includes(id)
            ? this.openIds.filter((x) => x !== id)
            : [...this.openIds, id];
    }

    _communityBase() {
        try {
            const path = window.location.pathname || '';
            const idx = path.indexOf('/s/');
            if (idx >= 0) {
                return path.substring(0, idx + 2);
            }
            if (path.endsWith('/s')) {
                return path;
            }
        } catch (e) {
            // ignore
        }
        return '/recruitmentapplicant/s';
    }
}
