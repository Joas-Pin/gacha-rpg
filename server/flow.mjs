// Shared domain programs: run synchronously for SQLite, asynchronously for PostgreSQL.
// A yielded rejection is thrown into the generator so transaction rollback runs.
export function runFlow(db,iterator){
 if(db.isAsync)return runAsync(iterator);
 let step=iterator.next();
 while(!step.done){
  if(step.value&&typeof step.value.then==='function')throw Error('async_value_in_sqlite_transaction');
  step=iterator.next(step.value);
 }
 return step.value;
}
async function runAsync(iterator){
 let step=iterator.next();
 while(!step.done){
  let value;
  try{value=await step.value;}catch(err){step=iterator.throw(err);continue;}
  step=iterator.next(value);
 }
 return step.value;
}
export function* transactionSteps(db,fn){
 yield db.exec('BEGIN IMMEDIATE');
 try{
  const value=yield* fn();
  yield db.exec('COMMIT');
  return value;
 }catch(err){
  try{yield db.exec('ROLLBACK');}catch(rollbackError){
   if(db.isAsync)db.invalidate();
   else throw new AggregateError([err,rollbackError],'rollback_failed');
  }
  throw err;
 }
}
export function transactionFlow(db,fn){return runFlow(db,transactionSteps(db,fn));}
