;; Lisp: 半分ずつ。0.12秒ごとに、指までの残りの半分だけ進む
(let ((x 0.0) (timer 0.0))
  (loop
    (let ((finger (read *standard-input* nil))
          (down (read *standard-input* nil))
          (dt (read *standard-input* nil)))
      (unless dt (return))
      (incf timer dt)
      (cond ((= down 2) (setf x 0.0))
            ((= down 0) (decf x (* x (min 1 (* 12 dt)))))
            ((> timer 0.12) (setf timer 0.0)
                            (incf x (/ (- finger x) 2))))
      (format t "~,5f~%" x)
      (finish-output))))
