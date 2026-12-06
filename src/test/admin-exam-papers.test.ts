import {describe,it,expect} from 'vitest';
import {workflowTargets,workflowNotice,parseQuestionIds,isExamOnlyId,BULK_MAX} from '@/lib/admin/bulk';
describe('Examens blancs et publication groupée',()=>{
 const drafts=[{id:'a',status:'draft'},{id:'b',status:'pending'},{id:'c',status:'verified'},{id:'d',status:'draft'}];
 it('applique chaque étape uniquement aux brouillons sélectionnés au bon statut',()=>{
  const ids=new Set(['a','b','c']);
  expect(workflowTargets(drafts,ids,'question_submit').map(d=>d.id)).toEqual(['a']);
  expect(workflowTargets(drafts,ids,'question_verify').map(d=>d.id)).toEqual(['b']);
  expect(workflowTargets(drafts,ids,'question_publish').map(d=>d.id)).toEqual(['c']);
  const many=Array.from({length:BULK_MAX+5},(_,i)=>({id:String(i),status:'draft'}));
  expect(workflowTargets(many,new Set(many.map(d=>d.id)),'question_submit')).toHaveLength(BULK_MAX);
 });
 it('résume le résultat en français',()=>{expect(workflowNotice(3,0)).toBe('3 questions traitées.');expect(workflowNotice(1,2)).toBe('1 question traitée · 2 en erreur.');});
 it('lit une liste d’IDs collée en gardant l’ordre et sans doublon',()=>{expect(parseQuestionIds('paper-01-001\npaper-01-002, paper-01-001 ;paper-01-003\n\n')).toEqual(['paper-01-001','paper-01-002','paper-01-003']);});
 it('reconnaît les questions réservées aux examens blancs par leur préfixe',()=>{expect(isExamOnlyId('paper-01-001')).toBe(true);expect(isExamOnlyId('exam-13')).toBe(false);expect(isExamOnlyId('dd-001-divorce')).toBe(false);});
});
