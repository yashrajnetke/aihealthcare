const id = v => typeof v === 'string' && v.length > 0 && v.length <= 128 && !/[^A-Za-z0-9_-]/.test(v) &&
  !/^__.*__$/.test(v);
const groups=['A+','A-','B+','B-','AB+','AB-','O+','O-'];
const components=['redCells','platelets','plasma','wholeBlood'];
const validStock = d => groups.includes(d?.group) && components.includes(d?.component) &&
  Number.isSafeInteger(d?.units) && d.units>=0 && d.units<=10000 &&
  Number.isSafeInteger(d?.version) && d.version>=0 && d.version<Number.MAX_SAFE_INTEGER && d.reviewed===true;
const activeMember = d => d?.active===true && id(d.organizationId) && ['hospital','bloodBank'].includes(d.role);
const canUpdateBed = (bed,hospitalId) => id(hospitalId) && bed?.hospitalId===hospitalId && ['available','needsReview','unavailable'].includes(bed.state);
module.exports={id,groups,components,validStock,activeMember,canUpdateBed};
